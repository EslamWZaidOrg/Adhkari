import { api, upload } from './api.js';
import { cairoInput, cairoTime, fromCairo } from './app.js';
import { errorText, t } from './i18n.js';
import { decode, cropRect, draw, process, RATIOS } from './images.js';
import { render, rename, state } from './main.js';
import { newsLine, newsText, notifyFields, notifyOf, told } from './notify.js';
import { ask, asTyped, button, fail, field, h, icon, iconButton, notice, toast } from './ui.js';

const AUTOSAVE_MS = 1500;
const BLOCKS = { h: 'text-h', p: 'paragraph', quote: 'quotes', li: 'list-bullets' };
/** The fields whose change makes the tick "I checked it" no longer true. */
const REVIEWED = new Set(['title', 'summary', 'source', 'sourceUrl', 'reviewedBy', 'body', 'image', 'religious']);

export async function editorView({ id, params, page }) {
  const { categories } = await api('categories');
  let item = page === 'item' ? (await api(`items/${id}`)).item : null;
  const type = item?.type ?? (params.get('type') === 'image' ? 'image' : 'article');
  const draft = {
    category: item?.category ?? null, title: item?.title ?? '', summary: item?.summary ?? '', source: item?.source ?? '',
    sourceUrl: item?.sourceUrl ?? '', reviewedBy: item?.reviewedBy ?? '', religious: item?.religious ?? true,
    reviewConfirmed: item?.reviewConfirmed ?? false, image: item?.image ?? null, thumb: item?.thumb ?? null,
    body: item?.body?.length ? item.body.map((b) => ({ ...b })) : type === 'article' ? [{ t: 'p', text: '' }] : [],
  };
  let imageUrl = item?.imageInfo?.url ?? null;
  let version = 0; // Counts edits; `savedVersion` is the one the server has.
  let savedVersion = 0;
  let saving = null;
  let timer = null;
  let conflict = null;
  let view = 'form';

  const stateLine = h('div', { class: 'save-state', role: 'status' });
  const actions = h('div', { class: 'row' }); // Stays in sight while scrolling.
  const extras = h('div', { class: 'row' }); // The rarer actions, under it.
  const warnings = h('div', { class: 'stack warnings', 'aria-live': 'polite' });
  const preview = h('div', { class: 'screen' });
  const autosaves = () => !item || (item.state === 'draft' && !item.deletedAt);
  const dirty = () => version !== savedVersion;

  function status(text, bad = false) {
    const busy = text === t('saved');
    stateLine.className = `save-state ${bad ? 'bad' : ''}`;
    stateLine.replaceChildren(...[busy && icon('cloud-check'), h('span', {}, text)].filter(Boolean));
  }

  function changed(key) {
    version++;
    if (REVIEWED.has(key) && draft.reviewConfirmed) {
      draft.reviewConfirmed = false;
      tick.checked = false;
    }
    status(t('unsaved'));
    drawPreview();
    clearTimeout(timer);
    if (autosaves() && !conflict) timer = setTimeout(() => save().catch(() => {}), AUTOSAVE_MS);
  }

  /** Sends what is on screen. Calls wait for each other, so one version is never saved twice. */
  async function save() {
    // A new crop may still be on its way: saving before it would keep the old one.
    await pictureReady();
    clearTimeout(timer);
    while (saving) await saving.catch(() => {});
    if (item && !dirty()) return;
    const sent = version;
    status(t('saving'));
    saving = (async () => {
      const json = { ...draft, type, body: type === 'article' ? draft.body : [] };
      const done = item
        ? await api(`items/${item.id}`, { method: 'PUT', json: { ...json, baseUpdatedAt: item.updatedAt } })
        : await api('items', { method: 'POST', json });
      const isNew = !item;
      item = done.item;
      savedVersion = sent;
      if (isNew) {
        rename(`#/item/${item.id}`);
        drawActions();
      }
      status(dirty() ? t('unsaved') : t('saved'));
      warnings.replaceChildren();
    })();
    try {
      await saving;
    } catch (e) {
      report(e);
      throw e;
    } finally {
      saving = null;
    }
  }

  function report(e) {
    if (e.code === 'conflict') {
      conflict = e.data.item;
      status(t('conflict'), true);
      warnings.replaceChildren(notice(t('conflict'), { danger: true }, h('div', { class: 'row' },
        button(t('loadTheirs'), () => { savedVersion = version; conflict = null; render(); }),
        button(t('keepMine'), async () => {
          item = { ...item, updatedAt: conflict.updatedAt, state: conflict.state };
          conflict = null;
          await save().catch(() => {});
        }, { kind: 'danger' }))));
    } else if (e.code === 'cannot_publish') {
      status(dirty() ? t('unsaved') : t('saved'), dirty());
      warnings.replaceChildren(notice(`${t('cannotPublish')} ${e.data.missing.map((m) => t(`miss_${m}`)).join('، ')}`, { danger: true }));
    } else {
      status(t('saveFailed'), true);
      warnings.replaceChildren(notice(errorText(e), { danger: true }));
    }
    warnings.scrollIntoView({ block: 'nearest' });
  }

  /** Only admins tell the people, and of one item only once. */
  const mayTell = () => state.role === 'admin' && !told(item);

  async function askPublish() {
    if (!mayTell()) return setState('published', 'donePublish');
    const news = notifyFields(item?.push?.text ?? newsText(draft.title.trim()));
    const values = await ask(t('publish'), { ok: t('publish'), fields: news.nodes });
    if (values) await setState('published', 'donePublish', notifyOf(values.tell, values.words));
  }

  async function setState(next, message, notify) {
    if (!(await pictureReady())) return;
    try {
      if (dirty() || !item) await save();
      item = (await api(`items/${item.id}/state`, { method: 'POST', json: { state: next, baseUpdatedAt: item.updatedAt, notify } })).item;
      warnings.replaceChildren();
      drawActions();
      status(t('saved'));
      // What came of the notification, when one was asked for.
      toast(notify && item.push ? `${t(message)}. ${newsLine(item.push)}` : t(message), Boolean(notify) && item.push?.state === 'failed');
    } catch (e) {
      if (e.code === 'cannot_publish' || e.code === 'conflict') report(e);
    }
  }

  async function togglePin() {
    try {
      if (dirty() || !item) await save();
      item = (await api(`items/${item.id}/pin`, { method: 'POST', json: { pinned: !item.pinned, baseUpdatedAt: item.updatedAt } })).item;
      drawActions();
      toast(t('done'));
    } catch (e) {
      fail(e);
    }
  }

  async function remove(forever) {
    if (!(await ask(t(forever ? 'confirmForever' : 'confirmTrash'), { danger: true }))) return;
    clearTimeout(timer);
    if (saving) await saving.catch(() => {});
    try {
      await api(`items/${item.id}${forever ? '?forever=1' : ''}`, { method: 'DELETE' });
      savedVersion = version;
      toast(t(forever ? 'done' : 'doneTrash'));
      location.hash = '#/items';
    } catch (e) {
      fail(e);
    }
  }

  async function tellAgain() {
    try {
      await api(`items/${item.id}/notify`, { method: 'POST', json: {} });
      item = (await api(`items/${item.id}`)).item;
      drawActions();
      toast(newsLine(item.push), item.push?.state === 'failed');
    } catch (e) {
      fail(e);
    }
  }

  async function schedule(publishAt, notify) {
    if (!(await pictureReady())) return;
    try {
      if (dirty() || !item) await save();
      item = (await api(`items/${item.id}/schedule`, { method: 'POST', json: { publishAt, notify, baseUpdatedAt: item.updatedAt } })).item;
      warnings.replaceChildren();
      drawActions();
      status(t('saved'));
      toast(t('done'));
    } catch (e) {
      report(e);
    }
  }

  async function askWhen() {
    const news = mayTell() && notifyFields(newsText(draft.title.trim()));
    const values = await ask(t('schedule'), {
      ok: t('save'),
      fields: [field(t('publishAt'), h('input', { type: 'datetime-local', name: 'at', required: true, dir: 'ltr', value: cairoInput(Date.now() + 86400_000) })), ...(news ? news.nodes : [])],
    });
    if (values) await schedule(new Date(fromCairo(values.at)).toISOString(), news ? notifyOf(values.tell, values.words) : undefined);
  }

  function drawActions() {
    const s = item?.state ?? 'draft';
    if (item?.deletedAt) {
      extras.replaceChildren();
      actions.replaceChildren(
        button(t('restore'), async () => {
          try {
            await api(`items/${item.id}/restore`, { method: 'POST', json: {} });
            toast(t('doneRestore'));
            render();
          } catch (e) {
            fail(e);
          }
        }, { kind: 'primary', iconName: 'arrow-counter-clockwise' }),
        button(t('deleteForever'), () => remove(true), { kind: 'danger', iconName: 'trash' }),
      );
      return;
    }
    const live = s === 'published';
    actions.replaceChildren(
      live
        ? button(t('saveChanges'), () => save().then(() => toast(t('saved'))).catch(() => {}), { kind: 'primary', iconName: 'check' })
        : button(t('publish'), askPublish, { kind: 'primary', iconName: 'eye' }),
    );
    extras.replaceChildren(...[
      s === 'hidden' && button(t('save'), () => save().catch(() => {}), { iconName: 'check' }),
      !live && !item?.publishAt && button(t('schedule'), askWhen, { iconName: 'clock-counter-clockwise' }),
      !live && item?.publishAt && button(t('unschedule'), () => schedule(null), { iconName: 'x' }),
      live && button(t('hide'), () => setState('hidden', 'doneHide'), { iconName: 'eye-slash' }),
      live && state.role === 'admin' && ['failed', 'off'].includes(item.push?.state) && button(t('sendAgain'), tellAgain, { iconName: 'arrow-counter-clockwise' }),
      s !== 'draft' && button(t('unpublish'), () => setState('draft', 'doneDraft')),
      item && button(t(item.pinned ? 'unpin' : 'pin'), togglePin, { iconName: 'push-pin' }),
      item && button(t('toTrash'), () => remove(false), { kind: 'danger', iconName: 'trash' }),
    ].filter(Boolean));
    note.replaceChildren(...[item?.publishAt && h('b', {}, t('scheduledFor', { at: cairoTime(item.publishAt) })), h('span', {}, t(live ? 'liveNote' : autosaves() ? 'autosaveOn' : 'unsaved')), item?.push && h('span', {}, newsLine(item.push))].filter(Boolean));
    note.hidden = !live && !autosaves() && !item?.publishAt && !item?.push;
  }

  // Inputs.
  const input = (key, props = {}) =>
    h(props.rows ? 'textarea' : 'input', { ...(props.rows ? {} : { type: 'text' }), ...asTyped, ...props, value: draft[key], oninput: (e) => { draft[key] = e.target.value; changed(key); } });
  const tick = h('input', { type: 'checkbox', checked: draft.reviewConfirmed, onchange: (e) => { draft.reviewConfirmed = e.target.checked; changed('reviewConfirmed'); } });
  const religiousFields = h('div', { class: 'stack' }, notice(t('neverFills')),
    field(t('reviewedBy'), input('reviewedBy', { maxlength: 100 })),
    h('label', { class: 'check' }, tick, h('span', {}, t('confirmReview'))));
  religiousFields.hidden = !draft.religious;
  const religious = h('input', { type: 'checkbox', checked: draft.religious, onchange: (e) => { draft.religious = e.target.checked; religiousFields.hidden = !draft.religious; changed('religious'); } });

  // The picture.
  const pictureBox = h('div', { class: 'stack' });
  let bitmap = null;
  let ratio = 'none';
  let shift = 0.5;
  let pictureTurn = 0;
  const file = h('input', { type: 'file', class: 'sr', accept: 'image/*', 'aria-label': t('choose'), onchange: () => take(file.files[0]) });
  let cropTimer;
  /** The crop was moved and is not sent yet. */
  let cropWaiting = false;
  /** Resolves to false when the picture on screen could not be sent. */
  let sending = Promise.resolve(true);

  function send() {
    clearTimeout(cropTimer);
    cropWaiting = false;
    sending = sendPicture();
    return sending;
  }

  async function pictureReady() {
    if (cropWaiting) send();
    let last;
    let ok;
    do {
      last = sending;
      ok = await last;
    } while (last !== sending);
    return ok;
  }

  async function take(chosen) {
    if (!chosen || item?.deletedAt) return;
    try {
      bitmap = await decode(chosen);
    } catch {
      toast(t('e_unsupported_image'), true);
      return;
    }
    ratio = 'none';
    shift = 0.5;
    file.value = '';
    await send();
  }

  async function sendPicture() {
    const mine = ++pictureTurn;
    drawPicture(true);
    try {
      const made = await process(bitmap, RATIOS[ratio], shift);
      const image = await upload(made.image);
      const thumb = await upload(made.thumb);
      if (mine !== pictureTurn) return true;
      draft.image = image.name;
      draft.thumb = thumb.name;
      imageUrl = image.url;
      changed('image');
    } catch (e) {
      fail(e);
      if (mine === pictureTurn) drawPicture();
      return false;
    }
    if (mine === pictureTurn) drawPicture();
    return true;
  }

  function drawPicture(busy = false) {
    const choose = button(t(draft.image || bitmap ? 'replace' : 'choose'), () => file.click(), { iconName: 'upload-simple' });
    const parts = [h('h2', {}, t(type === 'image' ? 'picture' : 'cover'))];
    if (bitmap) {
      // The canvas shows what will be kept.
      const rect = cropRect(bitmap, RATIOS[ratio], shift);
      const scale = Math.min(1, 720 / Math.max(rect.w, rect.h));
      parts.push(h('div', { class: 'cropper' }, draw(bitmap, rect, Math.round(rect.w * scale), Math.round(rect.h * scale))));
    } else if (imageUrl) parts.push(h('div', { class: 'cropper' }, h('img', { src: imageUrl, alt: '', class: 'shown' })));
    if (busy) parts.push(h('p', { class: 'muted', role: 'status' }, t('uploading')));
    if (bitmap) {
      parts.push(
        h('div', { class: 'chips', role: 'group', 'aria-label': t('cropAs') }, [['none', 'cropNone'], ['916', 'crop916'], ['11', 'crop11']].map(([key, label]) =>
          h('button', { type: 'button', class: 'chip', 'aria-pressed': String(ratio === key), onclick: () => { ratio = key; shift = 0.5; send(); } }, t(label)))),
        ...(ratio === 'none' ? [] : [field(t('cropMove'), h('input', { type: 'range', min: 0, max: 100, value: shift * 100, oninput: (e) => {
          shift = e.target.value / 100;
          const canvas = pictureBox.querySelector('canvas');
          const rect = cropRect(bitmap, RATIOS[ratio], shift);
          canvas.getContext('2d').drawImage(bitmap, rect.x, rect.y, rect.w, rect.h, 0, 0, canvas.width, canvas.height);
          clearTimeout(cropTimer);
          cropWaiting = true;
          cropTimer = setTimeout(send, 600);
        } }))]),
        h('p', { class: 'muted' }, t('cropHint')),
      );
    }
    if (draft.image || bitmap) {
      parts.push(h('div', { class: 'row' }, choose, button(t('remove'), () => {
        pictureTurn++;
        clearTimeout(cropTimer);
        cropWaiting = false;
        sending = Promise.resolve(true);
        draft.image = draft.thumb = imageUrl = bitmap = null;
        changed('image');
        drawPicture();
      }, { kind: 'quiet danger' })));
    } else {
      const drop = h('div', {
        class: 'drop',
        ondragover: (e) => { e.preventDefault(); drop.classList.add('over'); },
        ondragleave: () => drop.classList.remove('over'),
        ondrop: (e) => { e.preventDefault(); drop.classList.remove('over'); take(e.dataTransfer.files[0]); },
      }, icon('image'), h('p', {}, t('dropHere')), choose);
      parts.push(drop);
    }
    pictureBox.className = 'card stack';
    pictureBox.replaceChildren(...parts, file);
  }

  // The blocks of an article.
  const blocksBox = h('div', { class: 'stack' });
  function drawBlocks(focus) {
    const move = (i, by) => {
      const [block] = draft.body.splice(i, 1);
      draft.body.splice(i + by, 0, block);
      changed('body');
      drawBlocks();
    };
    const cards = draft.body.map((block, i) =>
      h('div', { class: `block ${block.t}` },
        h('div', { class: 'head' },
          h('span', { class: 'name' }, icon(BLOCKS[block.t]), t(block.t)),
          iconButton('arrow-up', t('moveUp'), () => move(i, -1), { disabled: i === 0 }),
          iconButton('arrow-down', t('moveDown'), () => move(i, 1), { disabled: i === draft.body.length - 1 }),
          iconButton('trash', t('delete'), () => { draft.body.splice(i, 1); changed('body'); drawBlocks(); }, { kind: 'danger' })),
        h('textarea', { ...asTyped, rows: 2, maxlength: 4000, 'aria-label': t(block.t), value: block.text, oninput: (e) => { block.text = e.target.value; changed('body'); } }),
        block.t === 'quote' && h('input', { type: 'text', ...asTyped, maxlength: 500, placeholder: t('quoteSource'), 'aria-label': t('quoteSource'), value: block.source ?? '', oninput: (e) => { block.source = e.target.value; changed('body'); } })));
    blocksBox.className = 'card stack';
    blocksBox.replaceChildren(h('h2', {}, t('body')), ...cards,
      h('div', { class: 'chips', role: 'group', 'aria-label': t('addBlock') }, Object.entries(BLOCKS).map(([kind, iconName]) =>
        button(t(kind), () => {
          if (draft.body.length >= 200) return toast(t('e_too_many_blocks'), true);
          draft.body.push({ t: kind, text: '' });
          changed('body');
          drawBlocks(true);
        }, { iconName, 'aria-label': `${t('addBlock')} ${t(kind)}` }))));
    if (focus) blocksBox.querySelectorAll('textarea')[draft.body.length - 1].focus();
  }

  function drawPreview() {
    const parts = [];
    if (imageUrl) parts.push(h('img', { src: imageUrl, alt: '' }));
    parts.push(h('h2', { dir: 'auto' }, draft.title || t('untitled')));
    if (draft.summary) parts.push(h('p', { class: 'muted', dir: 'auto' }, draft.summary));
    if (type === 'article') {
      let list = null;
      for (const block of draft.body) {
        if (!block.text.trim()) continue;
        if (block.t === 'li') {
          if (!list) parts.push((list = h('ul')));
          list.append(h('li', { dir: 'auto' }, block.text));
          continue;
        }
        list = null;
        if (block.t === 'quote') {
          parts.push(h('div', {}, h('blockquote', { dir: 'auto' }, block.text), ...[block.source && h('p', { class: 'muted', dir: 'auto' }, block.source)].filter(Boolean)));
        } else parts.push(h(block.t === 'h' ? 'h3' : 'p', { dir: 'auto' }, block.text));
      }
    }
    if (draft.source || draft.reviewedBy) {
      parts.push(h('footer', { class: 'muted' }, ...[
        draft.source && h('p', { dir: 'auto' }, `${t('source')}: ${draft.source}`),
        draft.religious && draft.reviewedBy && h('p', { dir: 'auto' }, `${t('reviewedBy')}: ${draft.reviewedBy}`),
      ].filter(Boolean)));
    }
    preview.replaceChildren(...parts);
  }

  const form = h('div', { class: 'form stack' },
    type === 'image' && pictureBox,
    h('div', { class: 'card stack' },
      field(t('title'), input('title', { maxlength: 120 })),
      field(t('summary'), input('summary', { maxlength: 300, rows: 2 })),
      field(t('section'), h('select', { value: draft.category ?? '', onchange: (e) => { draft.category = e.target.value || null; changed('category'); } },
        h('option', { value: '' }, t('noSection')), categories.map((c) => h('option', { value: c.id }, document.documentElement.lang === 'en' ? c.nameEn : c.nameAr))))),
    type === 'article' && blocksBox,
    type === 'article' && pictureBox,
    h('div', { class: 'card stack' },
      h('label', { class: 'check' }, religious, h('span', {}, t('religious'))),
      field(t('source'), input('source', { maxlength: 500, rows: 2 }), t('sourceHint')),
      field(t('sourceUrl'), input('sourceUrl', { type: 'url', maxlength: 500, dir: 'ltr' })),
      religiousFields));
  const side = h('div', { class: 'preview' }, h('h2', { class: 'sr' }, t('preview')), h('div', { class: 'phone' }, preview));
  const views = h('div', { class: 'switch views', role: 'group' });
  function show(next) {
    view = next;
    form.hidden = view !== 'form';
    side.hidden = view !== 'preview';
    views.replaceChildren(...[['form', 'edit'], ['preview', 'preview']].map(([key, label]) =>
      h('button', { type: 'button', 'aria-pressed': String(view === key), onclick: () => show(key) }, t(label))));
  }
  const note = h('p', { class: 'muted' });

  // A picture pasted anywhere on the page goes to the picture of the item.
  const paste = (e) => {
    const pasted = [...(e.clipboardData?.files ?? [])].find((f) => f.type.startsWith('image/'));
    if (pasted) {
      e.preventDefault();
      take(pasted);
    }
  };
  const unload = (e) => { if (dirty()) e.preventDefault(); };
  // A file dropped beside the box must not make the browser leave the page and open it.
  const stray = (e) => e.preventDefault();
  document.addEventListener('dragover', stray);
  document.addEventListener('drop', stray);
  document.addEventListener('paste', paste);
  window.addEventListener('beforeunload', unload);
  state.leave = async () => {
    if (dirty() && !item?.deletedAt) {
      if (autosaves() && !conflict) {
        try {
          await save();
        } catch {
          return false;
        }
      } else if (!(await ask(t('leaveUnsaved'), { ok: t('yes'), danger: true }))) return false;
    }
    return true;
  };
  state.cleanup = () => {
    clearTimeout(timer);
    clearTimeout(cropTimer);
    document.removeEventListener('paste', paste);
    document.removeEventListener('dragover', stray);
    document.removeEventListener('drop', stray);
    window.removeEventListener('beforeunload', unload);
  };

  drawPicture();
  if (type === 'article') drawBlocks();
  drawPreview();
  drawActions();
  show('form');
  status(item ? t('saved') : t('newNotSaved'));
  if (item?.deletedAt) for (const el of form.querySelectorAll('input, textarea, select, button')) el.disabled = true;

  return [
    h('div', { class: 'row' },
      h('a', { class: 'icon-button', href: '#/items', 'aria-label': t('back') }, icon('caret-left', 'back')),
      h('h1', { class: 'grow' }, t(type))),
    h('div', { class: 'savebar' }, stateLine, actions),
    warnings,
    extras,
    note,
    views,
    h('div', { class: 'editor' }, form, side),
  ];
}
