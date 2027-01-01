// The library as people see it: its order, with arrows to change it, beside a phone that shows it.
import { api } from './api.js';
import { lang, number, t } from './i18n.js';
import { button, fail, h, icon, iconButton, notice } from './ui.js';

/** Exactly what the app is given, page by page. */
async function shown(category) {
  const items = [];
  let cursor = '';
  let categories = [];
  do {
    const query = new URLSearchParams({ ...(category && { category }), ...(cursor && { cursor }) });
    const response = await fetch(`/v1/library?${query}`, { cache: 'no-store' });
    if (!response.ok) throw Object.assign(new Error(), { code: `${response.status}` });
    const page = await response.json();
    items.push(...page.items);
    categories = page.categories ?? categories;
    cursor = page.nextCursor ?? '';
  } while (cursor && items.length < 100);
  return { items, categories };
}

let chosen = '';

export async function shelfView() {
  const { categories } = await api('categories');
  const list = h('ul', { class: 'list' });
  const screen = h('div', { class: 'screen' });
  const name = (c) => (lang === 'en' ? c.nameEn : c.nameAr);

  const load = async () => {
    const data = await shown(chosen);
    const move = (id, direction) => async () => {
      try {
        await api(`items/${id}/move`, { method: 'POST', json: { direction } });
        await load();
      } catch (e) {
        fail(e);
      }
    };
    list.replaceChildren(...data.items.map((item, i) => {
      // An item moves among its own: the pinned stay above the rest.
      const first = i === 0 || data.items[i - 1].pinned !== item.pinned;
      const last = i === data.items.length - 1 || data.items[i + 1].pinned !== item.pinned;
      return h('li', { class: 'item wraps' },
        item.thumb ? h('img', { class: 'thumb', src: item.thumb.url, alt: '', loading: 'lazy' }) : h('span', { class: 'thumb' }, icon('article')),
        h('a', { class: 'grow plain', href: `#/item/${item.id}` }, h('h3', {}, h('bdi', {}, item.title)),
          item.pinned && h('span', { class: 'tag draft' }, icon('push-pin'), t('pinned'))),
        h('div', { class: 'row tight' },
          button(t('toTop'), move(item.id, 'top'), { kind: 'quiet', disabled: first }),
          iconButton('arrow-up', `${t('moveUp')}: ${item.title}`, move(item.id, 'up'), { disabled: first }),
          iconButton('arrow-down', `${t('moveDown')}: ${item.title}`, move(item.id, 'down'), { disabled: last })));
    }));
    if (!data.items.length) list.replaceChildren(h('li', { class: 'muted' }, t('noItems')));

    const used = categories.filter((c) => c.count > 0);
    screen.replaceChildren(
      h('h2', {}, t('library')),
      h('div', { class: 'search-look', 'aria-hidden': 'true' }, icon('magnifying-glass'), t('appSearch')),
      used.length ? h('div', { class: 'row tight' }, used.map((c) => h('span', { class: 'tag' }, name(c)))) : '',
      h('div', { class: 'tiles' }, data.items.map((item) =>
        h('figure', {}, item.thumb ? h('img', { src: item.thumb.url, alt: '' }) : h('span', { class: 'plate' }, icon('article')),
          h('figcaption', { dir: 'auto' }, item.title)))));
  };

  const chips = h('div', { class: 'chips' });
  const drawChips = () => chips.replaceChildren(...[{ id: '', nameAr: t('allSections'), nameEn: t('allSections') }, ...categories].map((c) =>
    h('button', { type: 'button', class: 'chip', 'aria-pressed': String(chosen === c.id), onclick: () => { chosen = c.id; drawChips(); load().catch(fail); } }, name(c))));
  drawChips();
  await load();

  return [
    h('div', { class: 'row spread' }, h('h1', {}, t('shelf')), h('a', { class: 'button quiet', href: '#/items' }, t('back'))),
    notice(t('shelfNote')),
    h('div', { class: 'row' }, h('a', { class: 'button', href: '#/categories' }, icon('folders'), h('span', {}, t('sections')))),
    chips,
    h('div', { class: 'shelf' }, list, h('section', { 'aria-label': t('preview') }, h('div', { class: 'phone' }, screen))),
  ];
}
