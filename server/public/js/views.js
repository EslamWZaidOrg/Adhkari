import { api, upload } from './api.js';
import { messageRow, messageState } from './app.js';
import { lang, number, size, t, when } from './i18n.js';
import { rename, render, state, toggles } from './main.js';
import { ask, button, fail, field, h, icon, iconButton, notice, toast } from './ui.js';
import { newsText, notifyFields, notifyOf } from './notify.js';
import { readZip, writeZip } from './zip.js';

const title = (text, ...actions) => h('div', { class: 'row spread' }, h('h1', {}, text), ...actions);

const historyList = (rows) =>
  rows.length
    ? h('ul', { class: 'history' }, rows.map((r) =>
        h('li', {}, icon('clock-counter-clockwise'),
          h('div', { class: 'grow' },
            h('div', {}, h('b', {}, r.admin), ` ${t(`a_${r.action}`)} `, r.title && (r.itemId && r.action !== 'delete' ? h('a', { href: `#/item/${r.itemId}`, dir: 'auto' }, r.title) : h('span', { dir: 'auto' }, r.title))),
            h('div', { class: 'muted' }, when(r.at))))))
    : h('p', { class: 'muted' }, t('nothingYet'));

export async function overviewView() {
  const data = await api('overview');
  const stat = (key, to) => h('a', { class: 'card stat', href: to }, h('b', {}, number(data.counts[key])), h('span', {}, t(key)));
  const share = Math.min(100, (data.media.bytes / data.maxBytes) * 100);
  const bar = h('i');
  bar.style.width = `${data.media.bytes ? Math.max(1, share) : 0}%`;
  const live = state.role === 'reviewer' ? null : await appToday();
  return [
    title(t('home'), h('a', { class: 'button primary', href: '#/new' }, icon('plus'), h('span', {}, t('add')))),
    ...(live ?? []),
    share >= 80 && notice(t('storageAlmost'), { danger: true }),
    h('div', { class: 'stats' }, stat('published', '#/items?state=published'), stat('draft', '#/items?state=draft'), stat('hidden', '#/items?state=hidden'), stat('trash', '#/items?state=trash')),
    h('div', { class: 'columns stack' },
      h('section', { class: 'card' }, h('h2', {}, t('storage')), h('div', { class: 'meter', role: 'img', 'aria-label': `${number(Math.round(share))}%` }, bar),
        h('p', { class: 'muted' }, `${size(data.media.bytes)} ${t('of')} ${size(data.maxBytes)} · ${t('files', { n: number(data.media.files) })}`)),
      data.recent && h('section', { class: 'card' }, h('h2', {}, t('recent')), historyList(data.recent), h('a', { class: 'button quiet', href: '#/history' }, t('allHistory')))),
  ];
}

/** For the manager: how the app is doing and what is before its users now. */
async function appToday() {
  const [stats, { messages }, config] = await Promise.all([api('stats'), api('messages'), api('app')]);
  const tile = (label, value) => h('a', { class: 'card stat', href: '#/stats' }, h('b', {}, number(value)), h('span', {}, t(label)));
  const current = messages.filter((m) => ['live', 'scheduled'].includes(messageState(m)));
  const off = Object.entries(config.switches).filter(([, s]) => !s.on);
  return [
    h('div', { class: 'stats' }, tile('activeToday', stats.active.today), tile('installs', stats.installs.total), tile('sharesToday', stats.shares.today), tile('shares', stats.shares.total)),
    chartCard(stats),
    h('section', { class: 'card stack' }, h('h2', {}, t('topShared')),
      stats.top.length
        ? h('ol', { class: 'top' }, stats.top.slice(0, 5).map((row) => h('li', {}, h('bdi', { class: 'clip', lang: row.text ? 'ar' : null }, row.text ?? sharedName(row)), h('b', {}, number(row.count)))))
        : h('p', { class: 'muted' }, t('nothingYet')),
      h('a', { class: 'button quiet', href: '#/stats' }, t('allStats'))),
    h('section', { class: 'stack' }, h('h2', {}, t('onTheApp')),
      ...off.map(([feature]) => notice(t('isOff', { f: t(`f_${feature}`) }), { danger: true })),
      current.length ? h('ul', { class: 'list' }, current.map((m) => messageRow(m))) : h('p', { class: 'muted' }, t('noLive')),
      h('a', { class: 'button quiet', href: '#/messages' }, t('messages'))),
  ];
}

export async function historyView() {
  const data = await api('history');
  return [title(t('history')), h('section', { class: 'card' }, historyList(data.history))];
}

const day = (iso) =>
  new Intl.DateTimeFormat(lang === 'ar' ? 'ar-EG' : 'en-GB', { day: 'numeric', month: 'short', timeZone: 'UTC' }).format(new Date(iso));

const sharedName = (row) => (row.id === 'app' ? t('sharedApp') : (row.title ?? row.id));

function chartCard(data) {
  const max = Math.max(0, ...data.days.map((d) => d.active));
  const bars = data.days.map((d) => {
    const bar = h('i', { title: `${day(d.day)}: ${number(d.active)}` });
    bar.style.height = d.active ? `${Math.max(2, (d.active / max) * 100)}%` : '0';
    return bar;
  });
  return h('section', { class: 'card' }, h('h2', {}, t('last30')),
    h('p', { class: 'muted' }, t('highest', { n: number(max) })),
    h('div', { class: 'chart', role: 'img', 'aria-label': `${t('last30')} · ${t('highest', { n: number(max) })}` }, bars),
    h('div', { class: 'row spread muted' }, h('span', {}, day(data.days[0].day)), h('span', {}, t('today'))));
}

const WAYS = new Set(['whatsapp', 'telegram', 'facebook', 'instagram', 'messenger', 'text', 'copy', 'save', 'file']);

const SOURCES = new Set(['play', 'apk', 'other', 'appstore', 'testflight', 'unknown']);
const versionName = (id) => (id === '' ? t('v_old') : id === 'other' ? t('v_other') : id);
const sourceName = (id) => t(`src_${SOURCES.has(id) ? id : 'unknown'}`);

/** Which versions the people use and where the app came from: totals only. */
function versionCards({ phones }) {
  if (!phones?.since) return [h('section', { class: 'card' }, h('h2', {}, t('versions')), h('p', { class: 'muted' }, t('v_none')))];
  const rows = (list, name, newest) => h('ul', { class: 'shares' }, list.map((row) => {
    const bar = h('i', {});
    // Set from here: the page allows no style attribute.
    bar.style.width = `${row.share}%`;
    return h('li', {},
      h('div', { class: 'row spread' },
        h('span', { class: 'row' }, h('b', {}, h('bdi', {}, name(row.id))), row.id === newest && h('span', { class: 'tag published' }, t('v_newest'))),
        h('b', {}, `${number(row.share)}%`)),
      h('div', { class: 'meter', 'aria-hidden': 'true' }, bar),
      h('p', { class: 'muted' }, t('v_counts', { today: number(row.today), week: number(row.average7) })));
  }));
  const day = (iso) => new Intl.DateTimeFormat(lang === 'ar' ? 'ar-EG' : 'en-GB', { day: 'numeric', month: 'long', timeZone: 'UTC' }).format(new Date(iso));
  const tags = (list, name) => h('div', { class: 'ways' }, list.map((x) => h('span', { class: 'tag' }, `${name(x.id)} ${number(x.count)}`)));
  const { old, newest } = phones;
  return [
    h('section', { class: 'card stack' }, h('h2', {}, t('versions')),
      rows(phones.versions, versionName, newest),
      (old.today > 0 || old.average7 > 0) && h('div', { class: 'stack old' },
        h('p', {}, h('b', {}, t('v_stillOld', { today: number(old.today), week: number(old.average7) }))),
        h('a', { class: 'button', href: `#/compose?announce=all&version=${encodeURIComponent(newest)}` }, icon('device-mobile'), h('span', {}, t('v_tell')))),
      h('p', { class: 'muted' }, t('v_note'))),
    h('section', { class: 'card stack' }, h('h2', {}, t('sources')), rows(phones.sources, sourceName)),
    phones.installs.length > 0 && h('section', { class: 'card stack' }, h('h2', {}, t('v_installs')),
      h('ul', { class: 'shares' }, phones.installs.map((row) => h('li', {},
        h('div', { class: 'row spread' }, h('span', {}, day(row.day)), h('b', {}, number(row.total))),
        tags(row.versions, versionName),
        tags(row.sources, sourceName))))),
  ];
}

export async function statsView() {
  const data = await api('stats');
  const head = [title(t('stats')), h('p', { class: 'muted' }, t('statsNote'))];
  const max = Math.max(0, ...data.days.map((d) => d.active));
  if (!max && !data.installs.total && !data.shares.total && !data.phones?.since) {
    return [...head, h('div', { class: 'card empty' }, icon('chart-bar'), h('p', {}, t('noStats')))];
  }
  const tiles = (heading, entries) =>
    h('section', { class: 'stack' }, h('h2', {}, t(heading)),
      h('div', { class: `stats ${entries.length === 3 ? 'three' : ''}` },
        entries.map(([label, value]) => h('div', { class: 'card stat' }, h('b', {}, number(value)), h('span', {}, t(label))))));
  const periods = (values) => [['today', values.today], ['last7', values.week], ['allTime', values.total]];
  // Copies of the app before this counted no way of sharing.
  const ways = (row) => {
    const known = row.how.map((w) => [WAYS.has(w.how) ? `way_${w.how}` : 'way_other', w.count]);
    const rest = row.count - row.how.reduce((sum, w) => sum + w.count, 0);
    return rest > 0 ? [...known, ['way_unknown', rest]] : known;
  };
  return [
    ...head,
    tiles('installs', periods(data.installs)),
    tiles('activePhones', [['activeToday', data.active.today], ['average7', data.active.average7]]),
    chartCard(data),
    ...versionCards(data),
    tiles('shares', periods(data.shares)),
    h('section', { class: 'card' }, h('h2', {}, t('topShared')),
      data.top.length
        ? h('ol', { class: 'top' }, data.top.map((row) => h('li', {},
          h('div', {},
            row.text
              ? [h('p', { class: 'dhikr', lang: 'ar', dir: 'rtl' }, row.text), h('p', { class: 'muted source', lang: 'ar', dir: 'rtl' }, row.source)]
              : h('bdi', {}, sharedName(row)),
            h('div', { class: 'ways' }, ways(row).map(([how, n]) => h('span', { class: 'tag' }, `${t(how)} ${number(n)}`)))),
          h('b', {}, number(row.count)))))
        : h('p', { class: 'muted' }, t('nothingYet'))),
  ];
}

export function newView() {
  const choice = (type, iconName, label) => h('a', { class: 'item', href: `#/edit?type=${type}` }, h('span', { class: 'thumb' }, icon(iconName)), h('h2', {}, t(label)));
  return [title(t('whatNew')), h('div', { class: 'list' }, choice('image', 'image', 'newImage'), choice('article', 'article', 'newArticle'))];
}

const stateTag = (item) =>
  h('span', { class: `tag ${item.deletedAt ? '' : item.state}` }, t(item.deletedAt ? 'trash' : item.state));

export async function listView({ params }) {
  const { categories } = await api('categories');
  const filters = { q: params.get('q') ?? '', type: params.get('type') ?? '', category: params.get('category') ?? '', state: params.get('state') ?? '', page: Number(params.get('page') ?? 0) };
  const results = h('div', { class: 'stack' });
  const select = (name, label, options) =>
    h('select', { 'aria-label': label, class: 'grow', onchange: (e) => load({ [name]: e.target.value, page: 0 }), value: filters[name] },
      options.map(([value, text]) => h('option', { value }, text)));
  let turn = 0;

  // Several at once: the ids chosen, or null when not choosing.
  let chosen = null;
  let onPage = [];
  const bar = h('div', { class: 'card stack bulk', hidden: true });
  const count = h('b', { role: 'status' });
  const many = async (action) => {
    if (!chosen.size) return;
    const json = { ids: [...chosen], action };
    const label = t(`b_${action}`);
    if (action === 'category') {
      const values = await ask(label, {
        ok: t('save'),
        fields: [field(t('section'), h('select', { name: 'category' }, h('option', { value: '' }, t('noSection')), categories.map((c) => h('option', { value: c.id }, document.documentElement.lang === 'en' ? c.nameEn : c.nameAr))))],
      });
      if (!values) return;
      json.category = values.category || null;
    } else {
      // One notification for all that this publishes.
      const news = action === 'publish' && state.role === 'admin' && notifyFields(newsText(''));
      const values = await ask(t('confirmBulk', { action: label, n: number(chosen.size) }), { danger: action === 'trash', fields: news ? news.nodes : [] });
      if (!values) return;
      if (news) json.notify = notifyOf(values.tell, values.words);
    }
    try {
      const done = await api('items/bulk', { method: 'POST', json });
      toast(done.failed.length
        ? `${t('bulkDone', { n: number(done.done) })} ${t('bulkFailed', { n: number(done.failed.length), names: done.failed.map((f) => f.title || t('untitled')).join('، ') })}`
        : t('bulkDone', { n: number(done.done) }), done.failed.length > 0);
      chosen.clear();
      await load();
    } catch (e) {
      fail(e);
    }
  };
  const selecting = button(t('select'), () => {
    chosen = chosen ? null : new Set();
    selecting.querySelector('span').textContent = t(chosen ? 'selectDone' : 'select');
    load().catch(fail);
  }, { iconName: 'check-circle' });
  bar.append(
    h('div', { class: 'row spread' }, count, button(t('selectAll'), () => { onPage.forEach((id) => chosen.add(id)); load().catch(fail); }, { kind: 'quiet' })),
    h('div', { class: 'row' }, ...['publish', 'hide', 'pin', 'unpin', 'category', 'trash'].map((a) => button(t(`b_${a}`), () => many(a), { kind: a === 'trash' ? 'danger' : '' }))));
  const drawCount = () => { count.textContent = t('selected', { n: number(chosen?.size ?? 0) }); };

  async function load(change = {}) {
    Object.assign(filters, change);
    const query = new URLSearchParams(Object.entries(filters).filter(([, v]) => v));
    // Kept in the address, so that "back" from an item returns to the same list.
    rename(`#/items${query.size ? `?${query}` : ''}`);
    const mine = ++turn;
    const data = await api(`items?${query}`);
    if (mine !== turn) return;
    onPage = data.items.map((item) => item.id);
    bar.hidden = !chosen || filters.state === 'trash';
    drawCount();
    const pick = (item) => h('input', {
      type: 'checkbox', class: 'pick', checked: chosen.has(item.id), 'aria-label': item.title || t('untitled'),
      onchange: (e) => { if (e.target.checked) chosen.add(item.id); else chosen.delete(item.id); drawCount(); },
    });
    const rows = data.items.map((item) =>
      h('li', { class: chosen ? 'row pickable' : null },
        chosen && filters.state !== 'trash' && pick(item),
        h('a', { class: 'item grow', href: `#/item/${item.id}` },
          item.thumbInfo ? h('img', { class: 'thumb', src: item.thumbInfo.url, alt: '', loading: 'lazy' }) : h('span', { class: 'thumb' }, icon(item.type === 'image' ? 'image' : 'article')),
          h('div', { class: 'grow' },
            h('h3', {}, h('bdi', {}, item.title || t('untitled'))),
            h('div', { class: 'row' }, stateTag(item), item.pinned && h('span', { class: 'tag draft' }, icon('push-pin'), t('pinned')), h('span', { class: 'tag' }, t(item.type)),
              item.publishAt && h('span', { class: 'tag draft' }, icon('clock-counter-clockwise'), t('scheduled')),
              item.category && h('span', { class: 'tag' }, categories.find((c) => c.id === item.category)?.[document.documentElement.lang === 'en' ? 'nameEn' : 'nameAr'] ?? item.category),
              h('span', { class: 'muted' }, when(item.updatedAt)))),
          icon('caret-left', 'turn'))));
    const pages = Math.ceil(data.total / data.pageSize);
    results.replaceChildren(
      h('p', { class: 'muted', role: 'status' }, t('count', { n: number(data.total) })),
      ...[filters.state === 'trash' && notice(t('trashNote'))].filter(Boolean),
      data.items.length ? h('ul', { class: 'list' }, rows) : h('div', { class: 'empty' }, icon('images'), h('p', {}, t('noItems'))),
      ...[pages > 1 && h('div', { class: 'row spread' },
        button(t('prev'), () => load({ page: filters.page - 1 }), { disabled: filters.page === 0 }),
        h('span', { class: 'muted' }, `${number(filters.page + 1)} / ${number(pages)}`),
        button(t('next'), () => load({ page: filters.page + 1 }), { disabled: filters.page + 1 >= pages }))].filter(Boolean),
    );
  }

  let timer;
  const search = h('input', {
    type: 'search', placeholder: t('search'), 'aria-label': t('search'), value: filters.q, dir: 'auto',
    oninput: (e) => { clearTimeout(timer); timer = setTimeout(() => load({ q: e.target.value, page: 0 }).catch(fail), 250); },
  });
  await load();
  return [
    title(t('library'), h('a', { class: 'button primary', href: '#/new' }, icon('plus'), h('span', {}, t('add')))),
    h('div', { class: 'row' }, h('a', { class: 'button', href: '#/shelf' }, icon('device-mobile'), h('span', {}, t('shelf'))), selecting),
    search,
    h('div', { class: 'row' },
      select('state', t('state'), [['', t('allStates')], ['published', t('published')], ['draft', t('draft')], ['hidden', t('hidden')], ['trash', t('trash')]]),
      select('type', t('type'), [['', t('allTypes')], ['image', t('image')], ['article', t('article')]]),
      select('category', t('section'), [['', t('allSections')], ...categories.map((c) => [c.id, document.documentElement.lang === 'en' ? c.nameEn : c.nameAr]), ['-', t('noSection')]])),
    bar,
    results,
  ];
}

const nameFields = (c = {}) => [
  field(t('nameAr'), h('input', { type: 'text', name: 'nameAr', required: true, maxlength: 40, dir: 'rtl', value: c.nameAr })),
  field(t('nameEn'), h('input', { type: 'text', name: 'nameEn', required: true, maxlength: 40, dir: 'ltr', value: c.nameEn })),
];

export async function categoriesView() {
  const { categories } = await api('categories');
  const change = (fn) => async () => {
    try {
      await fn();
    } catch (e) {
      if (e.code === 'category_not_empty') toast(t('notEmpty'), true);
      else fail(e);
    }
    render();
  };
  const add = change(async () => {
    const values = await ask(t('newSection'), { fields: nameFields(), ok: t('save') });
    if (values) await api('categories', { method: 'POST', json: values });
  });
  const move = (index, by) => change(async () => {
    const ids = categories.map((c) => c.id);
    [ids[index], ids[index + by]] = [ids[index + by], ids[index]];
    await api('categories', { method: 'PUT', json: { ids } });
  });
  return [
    title(t('sections'), button(t('newSection'), add, { kind: 'primary', iconName: 'plus' })),
    categories.length
      ? h('ul', { class: 'list' }, categories.map((c, i) =>
          h('li', { class: 'item category' },
            h('div', { class: 'grow' }, h('h3', { dir: 'rtl' }, c.nameAr), h('div', { class: 'muted' }, h('bdi', {}, c.nameEn), ` · ${t('count', { n: number(c.count) })}`)),
            h('div', { class: 'row' },
              iconButton('arrow-up', t('moveUp'), move(i, -1), { disabled: i === 0 }),
              iconButton('arrow-down', t('moveDown'), move(i, 1), { disabled: i === categories.length - 1 }),
              iconButton('pencil-simple', t('rename'), change(async () => {
                const values = await ask(t('rename'), { fields: nameFields(c), ok: t('save') });
                if (values) await api(`categories/${c.id}`, { method: 'PUT', json: values });
              })),
              iconButton('trash', t('delete'), change(async () => {
                if (c.count) return toast(t('notEmpty'), true);
                if (await ask(t('confirmSection'), { danger: true })) await api(`categories/${c.id}`, { method: 'DELETE' });
              }), { kind: 'danger' })))))
      : h('div', { class: 'empty' }, icon('folders'), h('p', {}, t('noSections'))),
  ];
}

// Backup.

function download(blob, name) {
  const a = h('a', { href: URL.createObjectURL(blob), download: name });
  document.body.append(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 60_000);
}

async function exportBackup(withPictures, status) {
  const data = await api('export');
  for (let next = data.next; next !== null; ) {
    const more = await api(`export?page=${next}`);
    data.items.push(...more.items);
    next = more.next;
  }
  delete data.next;
  const name = `adhkari-library-${data.exportedAt.slice(0, 10)}`;
  const json = new TextEncoder().encode(JSON.stringify(data, null, 1));
  if (!withPictures) return download(new Blob([json], { type: 'application/json' }), `${name}.json`);
  const files = [{ name: 'data.json', bytes: json }];
  for (const [i, m] of data.media.entries()) {
    status(`${number(i + 1)} / ${number(data.media.length)}`);
    const r = await fetch(`/media/${m.name}`);
    if (!r.ok) throw Object.assign(new Error(), { code: 'not_found' });
    files.push({ name: `media/${m.name}`, bytes: new Uint8Array(await r.arrayBuffer()) });
  }
  download(writeZip(files), `${name}.zip`);
}

const MIME = { webp: 'image/webp', jpg: 'image/jpeg', png: 'image/png' };

async function importBackup(file, overwrite, status) {
  let files = new Map();
  let data;
  try {
    if (file.name.endsWith('.zip')) {
      files = await readZip(file);
      data = JSON.parse(new TextDecoder().decode(files.get('data.json')));
    } else data = JSON.parse(await file.text());
  } catch {
    data = null;
  }
  if (data?.kind !== 'adhkari-library') throw Object.assign(new Error(), { code: 'bad_zip' });
  const media = [...files].filter(([name]) => name.startsWith('media/'));
  for (const [i, [name, bytes]] of media.entries()) {
    status(`${number(i + 1)} / ${number(media.length)}`);
    await upload(new Blob([bytes], { type: MIME[name.split('.').pop()] }));
  }
  const total = { added: 0, updated: 0, skipped: 0, drafted: 0, errors: 0 };
  for (let i = 0; i === 0 || i < data.items.length; i += 10) {
    const done = await api('import', { method: 'POST', json: { categories: i === 0 ? data.categories : [], items: data.items.slice(i, i + 10), overwrite, app: i === 0 ? data.app : undefined } });
    for (const key of ['added', 'updated', 'skipped', 'drafted']) total[key] += done[key];
    total.errors += done.errors.length;
  }
  return total;
}

export async function moreView() {
  if (state.role === 'reviewer') {
    const signOut = async () => {
      try {
        await api('logout', { method: 'POST', json: {} });
        state.username = null;
        render();
      } catch (e) {
        fail(e);
      }
    };
    return [
      title(t('more')),
      h('section', { class: 'card stack' }, h('h2', {}, state.username), h('p', { class: 'muted' }, t('role_reviewer')),
        button(t('signOut'), signOut, { iconName: 'sign-out' })),
    ];
  }
  const { admins } = await api('admins');
  const password = (name, label, autocomplete) => field(t(label), h('input', { type: 'password', name, required: true, autocomplete, dir: 'ltr' }));
  const act = (fn) => async () => {
    try {
      await fn();
    } catch (e) {
      fail(e);
    }
  };

  const progress = h('p', { class: 'muted', role: 'status' });
  const busy = async (fn) => {
    progress.textContent = t('working');
    try {
      await fn((s) => (progress.textContent = `${t('working')} ${s}`));
    } catch (e) {
      progress.textContent = '';
      fail(e);
    }
  };
  const overwrite = h('input', { type: 'checkbox' });
  const file = h('input', {
    type: 'file', class: 'sr', accept: '.zip,.json,application/zip,application/json', 'aria-label': t('importFile'),
    onchange: () => busy(async (status) => {
      const total = await importBackup(file.files[0], overwrite.checked, status);
      file.value = '';
      progress.textContent = t('importDone', Object.fromEntries(Object.entries(total).map(([k, v]) => [k, number(v)])));
    }),
  });

  return [
    title(t('more')),
    h('div', { class: 'columns stack' },
      h('section', { class: 'card stack' }, h('h2', {}, t('account')), h('p', {}, state.username),
        button(t('changePassword'), act(async () => {
          const values = await ask(t('changePassword'), { ok: t('save'), fields: [password('current', 'currentPassword', 'current-password'), password('next', 'newPassword', 'new-password'), h('p', { class: 'muted' }, t('passwordRule'))] });
          if (!values) return;
          await api('password', { method: 'POST', json: values });
          toast(t('done'));
        }), { iconName: 'gear-six' }),
        button(t('signOut'), act(async () => { await api('logout', { method: 'POST', json: {} }); state.username = null; render(); }), { iconName: 'sign-out' }),
        button(t('signOutAll'), act(async () => { await api('logout-all', { method: 'POST', json: {} }); state.username = null; render(); }), { kind: 'danger' }),
        toggles()),
      h('section', { class: 'card stack' }, h('h2', {}, t('backup')), h('p', { class: 'muted' }, t('backupNote')),
        button(t('exportZip'), () => busy(async (s) => { await exportBackup(true, s); progress.textContent = t('done'); }), { kind: 'primary', iconName: 'download-simple' }),
        button(t('exportJson'), () => busy(async (s) => { await exportBackup(false, s); progress.textContent = t('done'); }), { iconName: 'download-simple' }),
        h('label', { class: 'check' }, overwrite, h('span', {}, t('overwrite'))),
        button(t('importFile'), () => file.click(), { iconName: 'upload-simple' }), file, progress),
      h('section', { class: 'card stack' }, h('h2', {}, t('admins')),
        h('ul', {}, admins.map((a) => h('li', { class: 'row spread' }, h('span', {}, a.username, a.username === state.username ? ` ${t('you')}` : ''),
          h('span', { class: 'tag' }, t(`role_${a.role}`)),
          a.username !== state.username && button(t(a.role === 'reviewer' ? 'makeAdmin' : 'makeReviewer'), act(async () => {
            const role = a.role === 'reviewer' ? 'admin' : 'reviewer';
            const values = await ask(`${a.username}: ${t(`role_${role}`)}`, { ok: t('save'), fields: [password('current', 'currentPassword', 'current-password')] });
            if (!values) return;
            await api(`admins/${a.id}`, { method: 'PUT', json: { ...values, role } });
            render();
          }), { kind: 'quiet' }),
          a.username !== state.username && iconButton('trash', `${t('removeAdmin')} ${a.username}`, act(async () => {
            const values = await ask(`${t('removeAdmin')} ${a.username}`, { danger: true, fields: [password('current', 'currentPassword', 'current-password')] });
            if (!values) return;
            await api(`admins/${a.id}`, { method: 'DELETE', json: values });
            render();
          }), { kind: 'danger' })))),
        button(t('addAdmin'), act(async () => {
          const values = await ask(t('addAdmin'), { ok: t('save'), fields: [
            field(t('username'), h('input', { type: 'text', name: 'username', required: true, autocomplete: 'off', autocapitalize: 'off', dir: 'ltr' }), t('usernameRule')),
            password('password', 'newPassword', 'new-password'),
            field(t('role'), h('select', { name: 'role' }, h('option', { value: 'reviewer' }, t('role_reviewer')), h('option', { value: 'admin' }, t('role_admin')))),
            password('current', 'currentPassword', 'current-password')] });
          if (!values) return;
          await api('admins', { method: 'POST', json: values });
          render();
        }), { iconName: 'plus' }))),
  ];
}
