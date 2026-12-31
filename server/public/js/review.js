// The content review section: the sheets of the project's own adhkar, read and decided one by one.
// Only an admin can approve in bulk. No religious text is written or changed by the dashboard itself.
import { api } from './api.js';
import { parseCsv, writeCsv } from './csv.js';
import { number, t } from './i18n.js';
import { render, state } from './main.js';
import { asTyped, button, fail, field, h, icon, notice, toast } from './ui.js';

const DECISIONS = [
  ['معتمد', 'r_approve', 'published'],
  ['يحتاج تعديل', 'r_needs', 'draft'],
  ['مرفوض', 'r_reject', 'rejected'],
];
const PER_PAGE = 30;
const filters = { sheet: 'adhkar', decision: 'all', level: 'all', category: '', q: '', page: 0 };

const tagOf = (decision) => {
  const [, key, cls] = DECISIONS.find((d) => d[0] === decision) ?? ['', 'r_pending', ''];
  return h('span', { class: `tag ${cls}` }, t(key));
};

const plain = (s) => s.normalize('NFD').replace(/[\u064B-\u065F\u0670\u0640\u06D6-\u06ED]/g, '').replace(/[أإآٱ]/g, 'ا').toLowerCase();

function matching(rows) {
  const q = plain(filters.q.trim());
  return rows.filter(
    (r) =>
      (filters.decision === 'all' || r.decision === (filters.decision === 'none' ? '' : filters.decision)) &&
      (filters.level === 'all' || r.level === (filters.level === 'none' ? '' : filters.level)) &&
      (!filters.category || r.category.split(' + ').includes(filters.category)) &&
      (!q || plain(`${r.id} ${r.text}`).includes(q)),
  );
}

async function load(sheet) {
  return (await api(`review?sheet=${sheet}`)).rows;
}

// --- Upload and download ---

async function sendSheets(files) {
  const texts = await Promise.all([...files].map(async (f) => ({ name: f.name, text: await f.text() })));
  const notes = new Map();
  let sheet = null;
  let table = null;
  for (const { text } of texts) {
    const rows = parseCsv(text);
    if (rows[0]?.includes('المعرّف')) {
      table = rows;
      sheet = rows[0].includes('النص العربي') ? 'translation' : 'adhkar';
    } else {
      // The triage notes: id, level, note, separated by tabs.
      for (const line of text.replace(/^\uFEFF/, '').split(/\r?\n/)) {
        const [id, level, ...note] = line.split('\t');
        if (level === 'A' || level === 'B') notes.set(id.trim(), { level, note: note.join(' ') });
      }
    }
  }
  if (!table) throw Object.assign(new Error(), { code: 'bad_sheet' });
  const [columns, ...lines] = table;
  const rows = lines.map((line, ord) => {
    const data = Object.fromEntries(columns.map((c, i) => [c, line[i] ?? '']));
    // Translations carry no triage notes of their own.
    const note = sheet === 'adhkar' ? notes.get(data['المعرّف'].trim()) : undefined;
    return { ord, data, ...note };
  });
  let part = [];
  let size = 0;
  const flush = async () => {
    if (part.length) await api('review', { method: 'POST', json: { sheet, columns, rows: part } });
    part = [];
    size = 0;
  };
  for (const row of rows) {
    const bytes = new Blob([JSON.stringify(row)]).size;
    if (size + bytes > 200_000 || part.length === 100) await flush();
    part.push(row);
    size += bytes;
  }
  await flush();
  return { sheet, count: rows.length };
}

async function download(sheet) {
  const rows = [];
  let columns;
  let after = -1;
  while (after !== null) {
    const part = await api(`review-export?sheet=${sheet}&after=${after}`);
    columns = part.columns;
    rows.push(...part.rows);
    after = part.next;
  }
  // A leading space keeps a spreadsheet from reading typed text as a formula.
  const safe = (v) => (/^[=+\-@]/.test(v) ? ` ${v}` : v);
  const table = rows.map((r) =>
    columns.map((c) => {
      if (c === 'القرار') return r.decision;
      if (c === 'اسم المراجع' && r.decision) return safe(r.reviewer);
      return c in r.input ? safe(r.input[c]) : (r.data[c] ?? '');
    }),
  );
  const url = URL.createObjectURL(new Blob([writeCsv([columns, ...table])], { type: 'text/csv;charset=utf-8' }));
  const a = h('a', { href: url, download: `${sheet}_review_filled.csv` });
  document.body.append(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

async function approveAll(sheet, rows) {
  const pending = rows.filter((r) => !r.decision);
  const flagged = pending.filter((r) => r.level === 'A').length;
  if (!confirm(t('r_allConfirm', { n: number(pending.length - flagged), a: number(flagged) }))) return;
  const done = await api('review-approve-all', { method: 'POST', json: { sheet } });
  await render();
  toast(t('r_allDone', { n: number(done.approved), a: number(done.flagged), skipped: number(done.skipped) }));
}

// --- The list ---

async function listView() {
  const rows = await load(filters.sheet);
  const file = h('input', { type: 'file', accept: '.csv,.tsv,text/csv', multiple: true, class: 'sr', id: 'review-file' });
  file.addEventListener('change', async () => {
    if (!file.files.length) return;
    try {
      toast(t('r_uploading'));
      const done = await sendSheets(file.files);
      Object.assign(filters, { sheet: done.sheet, page: 0 });
      await render();
      toast(t('r_uploaded', { n: number(done.count) }));
    } catch (e) {
      fail(e);
    }
  });

  const sheets = h(
    'div',
    { class: 'switch' },
    ...['adhkar', 'translation'].map((s) =>
      h('button', { type: 'button', 'aria-pressed': String(filters.sheet === s), onclick: () => { Object.assign(filters, { sheet: s, page: 0, category: '', level: 'all' }); render(); } }, t(`r_${s}`)),
    ),
  );
  const admin = state.role === 'admin';
  const head = h('div', { class: 'row spread' }, h('h1', {}, t('review')),
    h('div', { class: 'row' },
      admin && button(t('r_upload'), () => file.click(), { iconName: 'upload-simple' }),
      admin && rows.some((r) => !r.decision) && button(t('r_approveAll'), () => approveAll(filters.sheet, rows).catch(fail), { iconName: 'warning' }),
      admin && rows.length > 0 && button(t('r_download'), () => download(filters.sheet).catch(fail), { kind: 'primary', iconName: 'download-simple' }),
      file));

  if (!rows.length) {
    return [head, sheets, h('div', { class: 'card empty' }, icon('upload-simple'), h('p', {}, t(admin ? 'r_empty' : 'r_emptyReviewer')))];
  }

  const count = (decision) => rows.filter((r) => r.decision === decision).length;
  const decided = rows.length - count('');
  const bar = h('i');
  bar.style.width = `${(decided / rows.length) * 100}%`;
  const summary = h('section', { class: 'card stack' },
    h('div', { class: 'row spread' }, h('b', {}, t('r_done', { n: number(decided), all: number(rows.length) }))),
    h('div', { class: 'meter' }, bar),
    h('div', { class: 'row' }, ...DECISIONS.map(([d, key, cls]) => h('span', { class: `tag ${cls}` }, `${t(key)}: ${number(count(d))}`)),
      h('span', { class: 'tag' }, `${t('r_pending')}: ${number(count(''))}`)));

  const list = h('div', { class: 'list' });
  const pager = h('div', { class: 'row spread' });
  const draw = () => {
    const found = matching(rows);
    const pages = Math.max(1, Math.ceil(found.length / PER_PAGE));
    filters.page = Math.min(filters.page, pages - 1);
    list.replaceChildren(
      ...found.slice(filters.page * PER_PAGE, (filters.page + 1) * PER_PAGE).map((r) =>
        h('a', { class: 'item', href: `#/review/${r.id}` },
          h('div', { class: 'grow' },
            h('h3', { class: 'dhikr-line', dir: filters.sheet === 'adhkar' ? 'rtl' : 'auto' }, r.text),
            h('div', { class: 'row' }, tagOf(r.decision), r.level && h('span', { class: `tag level-${r.level}` }, t(`r_level${r.level}`)),
              r.category && h('span', { class: 'muted' }, r.category), h('span', { class: 'muted', dir: 'ltr' }, r.id))))),
    );
    if (!found.length) list.append(h('p', { class: 'muted' }, t('noItems')));
    pager.replaceChildren(
      button(t('prev'), () => { filters.page--; draw(); }, { disabled: filters.page === 0 }),
      h('span', { class: 'muted' }, `${t('count', { n: number(found.length) })} · ${number(filters.page + 1)}/${number(pages)}`),
      button(t('next'), () => { filters.page++; draw(); }, { disabled: filters.page >= pages - 1 }),
    );
  };

  const select = (key, label, options) => {
    const el = h('select', { value: filters[key], 'aria-label': label, onchange: (e) => { filters[key] = e.target.value; filters.page = 0; draw(); } },
      ...options.map(([value, text]) => h('option', { value }, text)));
    return el;
  };
  const categories = [...new Set(rows.flatMap((r) => (r.category ? r.category.split(' + ') : [])))];
  const search = h('input', { type: 'search', value: filters.q, placeholder: t('r_search'), 'aria-label': t('r_search'), dir: 'auto', oninput: (e) => { filters.q = e.target.value; filters.page = 0; draw(); } });
  const bars = h('div', { class: 'filters' }, search,
    select('decision', t('r_decision'), [['all', t('r_allDecisions')], ['none', t('r_pending')], ...DECISIONS.map(([d, key]) => [d, t(key)])]),
    filters.sheet === 'adhkar' && select('level', t('r_level'), [['all', t('r_allLevels')], ['A', t('r_levelA')], ['B', t('r_levelB')], ['none', t('r_levelNone')]]),
    filters.sheet === 'adhkar' && select('category', t('section'), [['', t('allSections')], ...categories.map((c) => [c, c])]));
  draw();
  return [head, sheets, summary, notice(t(admin ? 'r_how' : 'r_howReviewer')), bars, list, pager];
}

// --- One record ---

// Columns the dashboard shows, in the order a reviewer reads them.
const SHOWN = {
  adhkar: ['الوقت', 'أقسام إضافية', 'الموقف', 'قبل النص', 'النص', 'الآيات', 'العدد', 'الفضل', 'الفضل المقتطع من الحديث', 'التخريج', 'أسئلة للمراجع', 'نص الحديث في المصدر', 'عبارات عن الحكم وردت في التخريج', 'المعاني', 'أحاديث مشابهة من HadeethEnc.com'],
  translation: ['النص العربي', 'الترجمة', 'النطق بحروف إنجليزية', 'الفضل بالإنجليزية', 'التخريج بالإنجليزية', 'المعاني بالإنجليزية', 'الموقف بالإنجليزية', 'الحديث كامل بالإنجليزية'],
};
const RELIGIOUS = new Set(['قبل النص', 'النص', 'الفضل', 'الفضل المقتطع من الحديث', 'نص الحديث في المصدر', 'النص العربي']);
const LONG = new Set(['نص الحديث في المصدر', 'المعاني', 'أحاديث مشابهة من HadeethEnc.com', 'الحديث كامل بالإنجليزية']);
// Correction column → the column it corrects.
const FIXES = {
  adhkar: [['تصحيح النص', 'النص'], ['تصحيح العدد', 'العدد'], ['تصحيح الموقف', 'الموقف'], ['تصحيح ما قبل النص', 'قبل النص'], ['تصحيح الفضل', 'الفضل'], ['تصحيح الفضل المقتطع', 'الفضل المقتطع من الحديث'], ['تصحيح التخريج', 'التخريج'], ['تصحيح المعاني', 'المعاني'], ['تصحيح الوقت', 'الوقت']],
  translation: [['تصحيح الترجمة', 'الترجمة'], ['تصحيح النطق بحروف إنجليزية', 'النطق بحروف إنجليزية'], ['تصحيح الفضل بالإنجليزية', 'الفضل بالإنجليزية'], ['تصحيح التخريج بالإنجليزية', 'التخريج بالإنجليزية'], ['تصحيح المعاني بالإنجليزية', 'المعاني بالإنجليزية']],
};

async function oneView(id) {
  const sheet = filters.sheet;
  const [{ row }, rows] = await Promise.all([api(`review/${id}?sheet=${sheet}`), load(sheet)]);
  const { data } = row;
  const found = matching(rows);
  // The record just decided may have left the filter, so the neighbours come from its place in the sheet.
  const here = rows.find((r) => r.id === id).ord;
  const after = found.find((r) => r.ord > here);
  const before = found.findLast((r) => r.ord < here);
  const go = (to) => { location.hash = to ? `#/review/${to.id}` : '#/review'; };

  let dirty = false;
  const touched = () => { dirty = true; };
  state.leave = async () => !dirty || confirm(t('r_unsaved'));

  const inputs = new Map();
  const control = (column, { area = false, value = row.input[column] ?? data[column] ?? '' } = {}) => {
    const el = area
      ? h('textarea', { ...asTyped, value, rows: '2', oninput: touched })
      : h('input', { type: 'text', ...asTyped, value, oninput: touched });
    inputs.set(column, el);
    return el;
  };

  const shown = SHOWN[sheet].filter((c) => data[c]?.trim()).map((c) => {
    const text = h('p', { class: RELIGIOUS.has(c) ? 'dhikr-text' : 'cell', dir: RELIGIOUS.has(c) ? 'rtl' : 'auto' }, data[c].trim());
    return LONG.has(c) ? h('details', {}, h('summary', {}, c), text) : h('div', {}, h('small', { class: 'muted' }, c), text);
  });

  const quran = Boolean(data['الآيات']?.trim());
  const fixes = FIXES[sheet].filter(([fix]) => !(quran && fix === 'تصحيح النص')).map(([fix, column]) => {
    const el = control(fix, { area: true, value: row.input[fix] ?? '' });
    const copy = data[column]?.trim() && button(t('r_copy'), () => { el.value = data[column].trim(); touched(); el.focus(); }, { kind: 'quiet', iconName: 'pencil-simple' });
    return h('div', { class: 'fix' }, field(fix, el), copy);
  });

  const grades = sheet === 'adhkar' && h('section', { class: 'card stack' },
    field('الحكم', control('الحكم'), quran ? t('r_quranNoGrade') : t('r_gradeHint')),
    field('من حكم به', control('من حكم به')),
    field('الأولوية', control('الأولوية'), t('r_priorityHint')));

  const note = control('ملاحظات المراجع', { area: true });
  const error = h('div', { role: 'alert' });

  const save = async (decision) => {
    error.replaceChildren();
    // Only what the reviewer changed is kept, so the sheet's own values stay as exported.
    const input = {};
    for (const [column, el] of inputs) {
      const value = el.value.trim();
      const original = column.startsWith('تصحيح') ? '' : (data[column] ?? '').trim();
      if (value !== original) input[column] = value;
    }
    const buttons = [...document.querySelectorAll('.decide button')];
    buttons.forEach((b) => (b.disabled = true));
    try {
      await api(`review/${id}?sheet=${sheet}`, { method: 'PUT', json: { sheet, version: row.version, decision, input } });
      dirty = false;
      toast(t('r_saved'));
      if (decision) go(after);
      else render();
    } catch (e) {
      buttons.forEach((b) => (b.disabled = false));
      error.replaceChildren(notice(t(`e_${e.code}`), { danger: true }));
      error.scrollIntoView({ block: 'center' });
    }
  };

  return [
    h('div', { class: 'row spread' },
      h('a', { class: 'button quiet', href: '#/review' }, t('back')),
      h('div', { class: 'row' },
        button(t('prev'), () => go(before), { disabled: !before }),
        button(t('next'), () => go(after), { disabled: !after }))),
    h('div', { class: 'row' }, h('h1', { dir: 'ltr' }, id), tagOf(row.decision), h('span', { class: 'muted' }, t('r_sheetRow', { n: number(rows.find((r) => r.id === id).ord + 2) }))),
    row.note && h('div', { class: `notice ${row.level === 'A' ? 'danger' : ''}` }, icon('warning'),
      h('div', { class: 'grow' }, h('b', {}, `${t('r_triage')} · ${t(`r_level${row.level}`)}`), h('p', { dir: 'rtl' }, row.note), h('small', { class: 'muted' }, t('r_triageNote')))),
    h('section', { class: 'card stack' }, ...shown),
    grades,
    h('details', { class: 'card', open: FIXES[sheet].some(([fix]) => row.input[fix]) }, h('summary', {}, t('r_fixes')),
      h('div', { class: 'stack' }, notice(t('r_fixHint')), ...fixes)),
    h('section', { class: 'card stack' },
      field(t('r_note'), note),
      error,
      h('div', { class: 'row decide' },
        ...DECISIONS.map(([d, key]) => button(t(key), () => save(d), { kind: d === 'معتمد' ? 'primary grow' : d === 'مرفوض' ? 'danger grow' : 'grow' })),
        button(row.decision ? t('r_clear') : t('r_saveOnly'), () => save(''), { kind: 'quiet' }))),
  ];
}

export const reviewView = ({ id }) => (id ? oneView(id) : listView());
