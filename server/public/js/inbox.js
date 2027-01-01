// What people sent from the app. Nothing here is public until an admin has checked it, filled in
// what any other item needs, and published it under their own name.
import { api, upload } from './api.js';
import { lang, number, t, when } from './i18n.js';
import { render } from './main.js';
import { decode, process } from './images.js';
import { asTyped, ask, button, fail, field, h, icon, notice, toast } from './ui.js';
import { newsText, notifyFields, notifyOf } from './notify.js';

const WHY = ['source', 'not_fit', 'duplicate', 'offensive', 'picture', 'rights'];
let tab = 'waiting';

const kindTag = (s) => h('span', { class: `tag ${s.kind === 'report' ? 'rejected' : 'draft'}` },
  t(s.kind === 'report' ? 's_report' : s.kind === 'image' ? 's_image' : `s_${s.type}`));

const act = (fn) => async () => {
  try {
    await fn();
  } catch (e) {
    fail(e);
    // Someone else may have decided in the meantime.
    if (e.code !== 'already_decided') return;
  }
  await render();
};

function reject(s) {
  return act(async () => {
    const values = await ask(t('s_reject'), {
      danger: true, ok: t('s_reject'),
      fields: [field(t('s_why'), h('select', { name: 'reason' }, WHY.map((w) => h('option', { value: w }, t(`why_${w}`)))))],
    });
    if (!values) return false;
    await api(`submissions/${s.id}/reject`, { method: 'POST', json: values });
    toast(t('s_rejected'));
  });
}

function reportCard(s) {
  const resolve = (hide) => act(async () => {
    await api(`submissions/${s.id}/resolve`, { method: 'POST', json: { hide } });
    toast(t('done'));
  });
  return h('li', { class: 'card stack' },
    h('div', { class: 'row' }, kindTag(s), h('span', { class: 'tag' }, t(`report_${s.reason}`)), h('span', { class: 'muted' }, when(s.createdAt))),
    h('h2', { dir: 'auto' }, s.itemTitle ?? t('p_gone')),
    s.text && h('p', { class: 'cell', dir: 'auto' }, s.text),
    h('div', { class: 'row' },
      h('a', { class: 'button primary', href: `#/item/${s.itemId}` }, t('s_openItem')),
      button(t('s_hideItem'), resolve(true), { iconName: 'eye-slash' }),
      button(t('s_resolved'), resolve(false), { iconName: 'check' }),
      button(t('s_dismiss'), act(() => api(`submissions/${s.id}/reject`, { method: 'POST', json: {} })), { kind: 'quiet' })));
}

const sentCard = (s) => h('li', { class: 'card stack' },
  h('div', { class: 'row' }, kindTag(s), h('span', { class: 'muted' }, when(s.createdAt))),
  h('h2', { dir: 'auto' }, s.title),
  s.image && h('img', { class: 'sent-picture', src: s.image.url, alt: s.title, loading: 'lazy' }),
  s.text && h('p', { class: 'cell clip', dir: 'auto' }, s.text),
  h('p', { class: 'muted' }, `${t('s_theirSource')}: `, h('bdi', {}, s.source)),
  s.name && h('p', { class: 'muted' }, t('s_from', { name: s.name })),
  h('div', { class: 'row' },
    h('a', { class: 'button primary', href: `#/inbox/${s.id}` }, t('s_review')),
    button(t('s_reject'), reject(s), { kind: 'danger' })));

const decidedCard = (s) => h('li', { class: 'item' },
  h('div', { class: 'grow' },
    h('div', { class: 'row' }, kindTag(s), h('span', { class: `tag ${s.state === 'approved' ? 'published' : 'rejected'}` }, t(s.kind === 'report' ? (s.state === 'approved' ? 's_resolved' : 's_dismiss') : `s_state_${s.state}`)),
      s.kind !== 'report' && s.state === 'rejected' && h('span', { class: 'muted' }, t(`why_${s.reason}`))),
    h('p', { class: 'muted' }, t('s_decidedBy', { who: s.decidedBy, at: when(s.decidedAt) }))),
  s.itemId && h('a', { class: 'button quiet', href: `#/item/${s.itemId}` }, t('s_openItem')));

async function queue() {
  const data = await api(`submissions${tab === 'decided' ? '?state=decided' : ''}`);
  const chip = (key, label) => h('button', { type: 'button', class: 'chip', 'aria-pressed': String(tab === key), onclick: () => { tab = key; render(); } }, label);
  return [
    h('h1', {}, t('inbox')),
    notice(t('inboxNote')),
    h('div', { class: 'chips' }, chip('waiting', t('s_waiting', { n: number(data.waiting) })), chip('decided', t('s_decided'))),
    data.submissions.length
      ? h('ul', { class: 'list' }, data.submissions.map((s) => (tab === 'decided' ? decidedCard(s) : s.kind === 'report' ? reportCard(s) : sentCard(s))))
      : h('div', { class: 'empty' }, icon('check-circle'), h('p', {}, t(tab === 'decided' ? 's_emptyDecided' : 's_empty'))),
  ];
}

/** The admin's own version of what was sent, filled in like any item, and published. */
async function check(id) {
  const [{ submissions }, { categories }] = await Promise.all([api('submissions'), api('categories')]);
  const s = submissions.find((x) => x.id === id);
  if (!s || s.kind === 'report') {
    location.hash = '#/inbox';
    return null;
  }
  const oneLine = (v) => v.replace(/\s*\n\s*/g, ' ');
  const image = s.kind === 'image';
  const input = (props) => h('input', { type: 'text', ...asTyped, ...props });
  const title = input({ value: s.title, maxlength: 120, required: true });
  const summary = h('textarea', { ...asTyped, maxlength: 300, rows: '2', value: image ? oneLine(s.text).slice(0, 300) : s.name ? t('s_credit', { name: s.name }) : '' });
  const category = h('select', {}, h('option', { value: '' }, t('noSection')), categories.map((c) => h('option', { value: c.id }, lang === 'en' ? c.nameEn : c.nameAr)));
  const text = !image && h('textarea', { ...asTyped, maxlength: 4000, rows: '6', value: s.text, required: true });
  const shape = !image && h('select', { value: s.type === 'saying' ? 'p' : 'quote' }, h('option', { value: 'quote' }, t('quote')), h('option', { value: 'p' }, t('p')));
  const source = h('textarea', { ...asTyped, maxlength: 500, rows: '2', value: oneLine(s.source) });
  const sourceUrl = input({ type: 'url', maxlength: 500, dir: 'ltr' });
  const reviewedBy = input({ maxlength: 100 });
  const tick = h('input', { type: 'checkbox' });
  const religiousFields = h('div', { class: 'stack' }, notice(t('neverFills')), field(t('reviewedBy'), reviewedBy),
    h('label', { class: 'check' }, tick, h('span', {}, t('confirmReview'))));
  const religious = h('input', { type: 'checkbox', checked: true, onchange: () => { religiousFields.hidden = !religious.checked; } });
  // A tick stands for the words as they were when it was given.
  for (const el of [title, summary, text, source, sourceUrl, reviewedBy].filter(Boolean)) el.addEventListener('input', () => { tick.checked = false; });
  const news = notifyFields(newsText(title.value.trim()));
  // The words follow the title until they are written over.
  let ownWords = false;
  news.words.addEventListener('input', () => { ownWords = true; });
  title.addEventListener('input', () => { if (!ownWords) news.words.value = newsText(title.value.trim()); });
  const problem = h('div', { role: 'alert' });
  const submit = button(t('publish'), null, { kind: 'primary wide', type: 'submit', iconName: 'eye' });

  const publish = async (e) => {
    e.preventDefault();
    submit.disabled = true;
    problem.replaceChildren();
    try {
      let pictures = {};
      if (image) {
        const blob = await (await fetch(s.image.url, { credentials: 'same-origin' })).blob();
        const made = await process(await decode(blob), null);
        pictures = { image: (await upload(made.image)).name, thumb: (await upload(made.thumb)).name };
      }
      await api(`submissions/${s.id}/approve`, {
        method: 'POST',
        json: {
          notify: notifyOf(news.tick.checked, news.words.value),
          title: title.value, summary: oneLine(summary.value), category: category.value || null, source: oneLine(source.value),
          sourceUrl: sourceUrl.value, reviewedBy: reviewedBy.value, religious: religious.checked, reviewConfirmed: tick.checked,
          body: image ? [] : [{ t: shape.value, text: text.value }], ...pictures,
        },
      });
      toast(t('s_published'));
      location.hash = '#/inbox';
    } catch (err) {
      submit.disabled = false;
      const missing = err.code === 'cannot_publish' && `${t('cannotPublish')} ${err.data.missing.map((m) => t(`miss_${m}`)).join('، ')}`;
      if (!missing) return fail(err);
      problem.replaceChildren(notice(missing, { danger: true }));
      problem.scrollIntoView({ block: 'center' });
    }
  };

  return [
    h('div', { class: 'row spread' }, h('h1', {}, t('s_approveTitle')), h('a', { class: 'button quiet', href: '#/inbox' }, t('back'))),
    notice(t('s_editNote')),
    h('form', { class: 'stack narrow', onsubmit: publish },
      h('section', { class: 'card stack' },
        h('div', { class: 'row' }, kindTag(s), s.name && h('span', { class: 'muted' }, t('s_from', { name: s.name }))),
        image && h('img', { class: 'sent-picture', src: s.image.url, alt: s.title }),
        field(t('title'), title),
        text && field(t('s_blockType'), shape),
        text && field(t('s_text'), text),
        field(t('summary'), summary),
        // Only the start fits; the rest must not be lost without a word.
        image && oneLine(s.text).length > 300 && notice(t('s_cut'), { danger: true }, h('p', { dir: 'auto' }, s.text)),
        field(t('section'), category)),
      h('section', { class: 'card stack' },
        h('label', { class: 'check' }, religious, h('span', {}, t('religious'))),
        field(t('source'), source, t('sourceHint')),
        field(t('sourceUrl'), sourceUrl),
        religiousFields),
      h('section', { class: 'card stack' }, news.nodes),
      problem,
      submit,
      button(t('s_reject'), reject(s), { kind: 'danger' })),
  ];
}

export const inboxView = ({ id }) => (id ? check(id) : queue());
