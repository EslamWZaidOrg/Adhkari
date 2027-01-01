// Two things of the app that the manager sets: the card of the most shared, and reciter pictures.
import { api, upload } from './api.js';
import { tabs } from './app.js';
import { cropRect, decode, draw, toFile } from './images.js';
import { lang, number, t } from './i18n.js';
import { render } from './main.js';
import { ask, button, fail, field, h, icon, iconButton, notice, toast } from './ui.js';

// --- The most shared ---

export async function popularView() {
  const data = await api('popular');
  const edit = { titleAr: data.titleAr, titleEn: data.titleEn, pinned: data.pinned.map((e) => e.id), hidden: data.hidden.map((e) => e.id) };
  const known = new Map([...data.counted, ...data.pinned, ...data.hidden].map((e) => [e.id, e]));

  const save = async (change = {}) => {
    try {
      await api('popular', { method: 'PUT', json: { ...edit, titleAr: titleAr.value, titleEn: titleEn.value, ...change } });
      toast(t('done'));
      await render();
    } catch (e) {
      fail(e);
    }
  };
  const pin = (id) => () => {
    if (edit.pinned.length >= 10) return toast(t('p_full'), true);
    save({ pinned: [...edit.pinned, id], hidden: edit.hidden.filter((x) => x !== id) });
  };
  const hide = (id) => () => save({ hidden: [...edit.hidden, id], pinned: edit.pinned.filter((x) => x !== id) });
  const reorder = (i, by) => () => {
    const pinned = [...edit.pinned];
    [pinned[i], pinned[i + by]] = [pinned[i + by], pinned[i]];
    save({ pinned });
  };

  const words = (e) => e.title ?? e.text ?? e.id;
  const row = (e, ...actions) => h('li', { class: 'item wraps' },
    h('div', { class: 'grow' },
      h('p', { class: e.title ? 'clip' : 'clip dhikr-line', dir: 'auto' }, words(e)),
      h('div', { class: 'row tight' }, h('span', { class: 'tag' }, e.count ? t('p_times', { n: number(e.count) }) : t('p_uncounted')), e.live === false && h('span', { class: 'tag rejected' }, t('p_gone')))),
    h('div', { class: 'row tight' }, actions));
  const section = (label, rows) => h('section', { class: 'stack' }, h('h2', {}, label), rows.length ? h('ul', { class: 'list' }, rows) : h('p', { class: 'muted' }, t('p_none')));

  const titleAr = h('input', { type: 'text', maxlength: 40, dir: 'rtl', value: data.titleAr });
  const titleEn = h('input', { type: 'text', maxlength: 40, dir: 'ltr', value: data.titleEn });

  const found = h('ul', { class: 'list' });
  let timer;
  let turn = 0;
  const choose = async (q) => {
    const mine = ++turn;
    const { choices } = await api(`popular/choices?q=${encodeURIComponent(q)}`);
    if (mine !== turn) return;
    found.replaceChildren(...choices.filter((c) => !edit.pinned.includes(c.id)).map((c) =>
      row({ ...c, count: known.get(c.id)?.count }, button(t('p_pin'), pin(c.id), { iconName: 'push-pin' }))));
  };
  const search = h('input', {
    type: 'search', dir: 'auto', placeholder: t('p_search'), 'aria-label': t('p_search'),
    oninput: (e) => { clearTimeout(timer); timer = setTimeout(() => choose(e.target.value).catch(fail), 300); },
  });
  await choose('');

  const taken = new Set([...edit.pinned, ...edit.hidden]);
  return [
    h('h1', {}, t('popular')),
    tabs('popular'),
    notice(t('popularNote', { days: number(data.days), min: number(data.minimum) })),
    h('form', { class: 'card stack', onsubmit: (e) => { e.preventDefault(); save(); } },
      field(t('p_title'), titleAr), field(t('p_titleEn'), titleEn),
      button(t('save'), null, { kind: 'primary', type: 'submit' })),
    section(t('p_pinned'), data.pinned.map((e, i) => row(e,
      iconButton('arrow-up', t('moveUp'), reorder(i, -1), { disabled: i === 0 }),
      iconButton('arrow-down', t('moveDown'), reorder(i, 1), { disabled: i === data.pinned.length - 1 }),
      button(t('p_remove'), () => save({ pinned: edit.pinned.filter((x) => x !== e.id) }), { kind: 'quiet', iconName: 'x' })))),
    section(t('p_counted'), data.counted.filter((e) => !taken.has(e.id)).map((e) => row(e,
      button(t('p_pin'), pin(e.id), { iconName: 'push-pin' }),
      button(t('p_hide'), hide(e.id), { kind: 'quiet', iconName: 'eye-slash' })))),
    ...(data.hidden.length ? [section(t('p_hidden'), data.hidden.map((e) => row(e,
      button(t('p_show'), () => save({ hidden: edit.hidden.filter((x) => x !== e.id) }), { iconName: 'eye' }))))] : []),
    h('section', { class: 'stack' }, h('h2', {}, t('p_add')), search, found),
  ];
}

// --- Reciter pictures ---

const SIDE = 512;

/** A square of the picture, small; faces are usually above the middle. */
async function square(file) {
  const bitmap = await decode(file);
  const rect = cropRect(bitmap, 1, bitmap.height > bitmap.width ? 0.2 : 0.5);
  const side = Math.min(SIDE, rect.w);
  return draw(bitmap, rect, side, side);
}

const filters = { q: '', only: false };

export async function recitersView() {
  const { reciters } = await api('reciters');
  const name = (r) => (lang === 'en' ? r.nameEn : r.nameAr);

  const sourceField = (value) => field(t('rc_source'), h('textarea', { name: 'source', required: true, maxlength: 300, rows: '2', dir: 'auto', value }), t('rc_sourceHint'));
  const send = async (r, json) => {
    await api(`reciters/${r.id}`, { method: 'PUT', json });
    toast(t('done'));
    await render();
  };

  const picker = h('input', { type: 'file', accept: 'image/png,image/jpeg,image/webp', hidden: true });
  let picking = null;
  picker.addEventListener('change', async () => {
    const [file] = picker.files;
    picker.value = '';
    if (!file || !picking) return;
    const r = picking;
    try {
      // Shown as it is drawn: the policy of the page allows no picture from memory.
      const canvas = await square(file);
      canvas.className = 'face big';
      const values = await ask(name(r), { ok: t('save'), fields: [canvas, sourceField(r.source ?? '')] });
      if (values) await send(r, { image: (await upload(await toFile(canvas, 0.85))).name, source: values.source });
    } catch (e) {
      fail(e);
    }
  });

  const editSource = (r) => async () => {
    const values = await ask(name(r), { ok: t('save'), fields: [sourceField(r.source)] });
    if (values) await send(r, values).catch(fail);
  };
  const removePicture = (r) => async () => {
    if (!(await ask(t('rc_confirmRemove', { name: name(r) }), { danger: true }))) return;
    try {
      await api(`reciters/${r.id}`, { method: 'DELETE' });
      toast(t('done'));
      await render();
    } catch (e) {
      fail(e);
    }
  };

  const list = h('ul', { class: 'list' });
  const plain = (s) => s.toLowerCase().replace(/[\u064B-\u065F]/g, '').replace(/[أإآ]/g, 'ا');
  const drawList = () => {
    const q = plain(filters.q.trim());
    const rows = reciters
      .filter((r) => (!filters.only || r.picture) && (!q || plain(`${r.nameAr} ${r.nameEn}`).includes(q)))
      // Those who have a picture first, so they are easy to look over.
      .sort((a, b) => Boolean(b.picture) - Boolean(a.picture));
    list.replaceChildren(...rows.slice(0, 60).map((r) =>
      h('li', { class: 'item wraps' },
        r.picture ? h('img', { class: 'face', src: r.picture, alt: '', loading: 'lazy' }) : h('span', { class: 'face thumb' }, icon('image')),
        h('div', { class: 'grow' }, h('h3', {}, name(r)), r.source && h('p', { class: 'muted', dir: 'auto' }, r.source)),
        h('div', { class: 'row tight' },
          button(t(r.picture ? 'rc_change' : 'rc_add'), () => { picking = r; picker.click(); }, { iconName: 'upload-simple' }),
          r.picture && button(t('rc_editSource'), editSource(r), { kind: 'quiet', iconName: 'pencil-simple' }),
          r.picture && button(t('rc_remove'), removePicture(r), { kind: 'danger', iconName: 'trash' })))));
    if (!rows.length) list.replaceChildren(h('li', { class: 'muted' }, t('noItems')));
  };
  drawList();

  return [
    h('h1', {}, t('reciters')),
    tabs('reciters'),
    notice(t('recitersNote')),
    h('input', { type: 'search', dir: 'auto', value: filters.q, placeholder: t('rc_search'), 'aria-label': t('rc_search'), oninput: (e) => { filters.q = e.target.value; drawList(); } }),
    h('label', { class: 'check' }, h('input', { type: 'checkbox', checked: filters.only, onchange: (e) => { filters.only = e.target.checked; drawList(); } }), h('span', {}, t('rc_only'))),
    picker,
    list,
  ];
}
