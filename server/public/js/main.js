import { api, session } from './api.js';
import { applyLang, errorText, lang, number, setLang, t } from './i18n.js';
import { applyTheme, button, fail, field, h, icon, theme } from './ui.js';
import { categoriesView, historyView, listView, moreView, newView, overviewView, statsView } from './views.js';
import { editorView } from './editor.js';
import { composeView, hijriView, messagesView, switchesView } from './app.js';
import { reviewView } from './review.js';
import { inboxView } from './inbox.js';
import { shelfView } from './shelf.js';
import { popularView, recitersView } from './extras.js';

const root = document.getElementById('app');
export const state = { username: null, role: null, needsSetup: false, leave: null, cleanup: null };

applyTheme();
applyLang();

const brand = () => h('div', { class: 'brand' }, h('img', { src: 'assets/icon.svg', alt: '' }), h('span', {}, t('appName')));

export const toggles = () =>
  h(
    'div',
    { class: 'row tools' },
    button(t('language'), () => { setLang(lang === 'ar' ? 'en' : 'ar'); render(); }, { kind: 'quiet', iconName: 'globe' }),
    button(theme() === 'dark' ? t('light') : t('dark'), () => { applyTheme(theme() === 'dark' ? 'light' : 'dark'); render(); }, { kind: 'quiet', iconName: theme() === 'dark' ? 'sun' : 'moon' }),
  );

function gate() {
  const setup = state.needsSetup;
  const username = h('input', { type: 'text', name: 'username', required: true, autocomplete: 'username', autocapitalize: 'off', dir: 'ltr' });
  const password = h('input', { type: 'password', name: 'password', required: true, autocomplete: setup ? 'new-password' : 'current-password', dir: 'ltr' });
  const token = h('input', { type: 'password', name: 'token', required: setup, autocomplete: 'off', dir: 'ltr' });
  const error = h('div', { role: 'alert' });
  const submit = button(setup ? t('createAccount') : t('signIn'), null, { kind: 'primary wide', type: 'submit' });
  const form = h(
    'form',
    {
      onsubmit: async (e) => {
        e.preventDefault();
        submit.disabled = true;
        error.replaceChildren();
        try {
          const json = { username: username.value, password: password.value, token: token.value };
          const done = await api(setup ? 'setup' : 'login', { method: 'POST', json });
          state.username = done.username;
          state.role = done.role;
          state.needsSetup = false;
          render();
        } catch (err) {
          error.replaceChildren(h('div', { class: 'notice danger' }, icon('warning'), h('span', {}, errorText(err))));
          submit.disabled = false;
        }
      },
    },
    brand(),
    setup && h('h1', {}, t('firstTitle')),
    setup && field(t('setupToken'), token, t('setupTokenHint')),
    field(t('username'), username, setup && t('usernameRule')),
    field(t('password'), password, setup && t('passwordRule')),
    error,
    submit,
    toggles(),
  );
  root.replaceChildren(h('div', { class: 'gate' }, form));
}

const tabs = [
  ['', 'house', 'home'],
  ['items', 'images', 'library'],
  ['inbox', 'download-simple', 'inboxShort'],
  ['categories', 'folders', 'sections'],
  ['review', 'check-circle', 'review'],
  ['messages', 'device-mobile', 'theApp'],
  ['more', 'dots-three', 'more'],
];

let turn = 0;

export async function render() {
  state.cleanup?.();
  state.cleanup = state.leave = null;
  if (!state.username) return gate();
  const mine = ++turn;
  const [path, query] = location.hash.replace(/^#\/?/, '').split('?');
  let [page, id] = path.split('/');
  const reviewer = state.role === 'reviewer';
  // The pages of the manager. The server refuses a reviewer whatever this does.
  if (reviewer && ['stats', 'history', 'messages', 'compose', 'switches', 'hijri', 'popular', 'reciters', 'inbox'].includes(page)) page = '';
  const params = new URLSearchParams(query);
  const sections = { item: 'items', edit: 'items', history: 'more', stats: '', compose: 'messages', switches: 'messages', hijri: 'messages', popular: 'messages', reciters: 'messages', new: 'items', shelf: 'items' };
  const current = sections[page] ?? page;
  const main = h('main', {}, h('p', { class: 'boot' }, '…'));
  const nav = h(
    'nav',
    { class: 'dock', 'aria-label': t('appName') },
    brand(),
    ...tabs.filter(([to]) => !(reviewer && (to === 'messages' || to === 'inbox'))).map(([to, iconName, label]) => h('a', { href: `#/${to}`, 'aria-current': current === to ? 'page' : null }, icon(iconName), h('span', {}, t(label)))),
  );
  root.replaceChildren(h('div', { class: 'shell' }, nav, main));
  // How many wait for a decision, on its tab.
  api('overview').then((data) => {
    if (data.submissions) nav.querySelector('a[href="#/inbox"]')?.append(h('b', { class: 'badge' }, number(data.submissions)));
  }).catch(() => {});
  const views = { '': overviewView, items: listView, new: newView, categories: categoriesView, more: moreView, history: historyView, stats: statsView, messages: messagesView, compose: composeView, switches: switchesView, hijri: hijriView, review: reviewView, inbox: inboxView, shelf: shelfView, popular: popularView, reciters: recitersView, item: editorView, edit: editorView };
  try {
    const view = await (views[page] ?? overviewView)({ id, params, page });
    if (mine === turn) {
      main.replaceChildren(...[view].flat().filter(Boolean));
      window.scrollTo(0, 0);
    }
  } catch (e) {
    if (mine === turn && state.username) {
      main.replaceChildren();
      fail(e);
    }
  }
}

session.onSignedOut = () => {
  if (!state.username) return;
  state.username = null;
  state.leave = null;
  render();
};

let currentHash = location.hash;
window.addEventListener('hashchange', async () => {
  if (location.hash === currentHash) return;
  // The editor saves or asks before it is left; false keeps the user there.
  if (state.leave && !(await state.leave())) {
    history.replaceState(null, '', currentHash || '#/');
    return;
  }
  currentHash = location.hash;
  render();
});
/** Changes the address without drawing the page again. */
export function rename(hash) {
  history.replaceState(null, '', hash);
  currentHash = location.hash;
}

try {
  const status = await api('status');
  state.username = status.username;
  state.role = status.role;
  state.needsSetup = status.needsSetup;
  render();
} catch (e) {
  root.replaceChildren(h('p', { class: 'boot' }, t('e_network')));
  fail(e);
}
