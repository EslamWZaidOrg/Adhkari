import { errorText, t } from './i18n.js';

/** Builds an element. Text goes in as text nodes only: nothing is ever parsed as HTML. */
export function h(tag, props = {}, ...children) {
  const el = document.createElement(tag);
  for (const [key, value] of Object.entries(props ?? {})) {
    if (value === undefined || value === null || value === false) continue;
    if (key.startsWith('on')) el.addEventListener(key.slice(2), value);
    else if (key === 'class') el.className = value;
    else if (key === 'value') continue;
    else if (key in el && typeof value === 'boolean') el[key] = value;
    else el.setAttribute(key, value === true ? '' : value);
  }
  el.append(...children.flat().filter((c) => c !== null && c !== undefined && c !== false));
  if (props?.value !== undefined && props.value !== null) el.value = props.value;
  return el;
}

export function icon(name, cls = '') {
  const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  svg.setAttribute('class', `i ${cls}`);
  svg.setAttribute('aria-hidden', 'true');
  const use = document.createElementNS('http://www.w3.org/2000/svg', 'use');
  use.setAttribute('href', `assets/icons.svg#${name}`);
  svg.append(use);
  return svg;
}

export const button = (label, onclick, { kind = '', iconName, type = 'button', ...rest } = {}) =>
  h('button', { type, class: `button ${kind}`, onclick, ...rest }, iconName && icon(iconName), h('span', {}, label));

export const iconButton = (iconName, label, onclick, props = {}) =>
  h('button', { type: 'button', class: `icon-button ${props.kind ?? ''}`, 'aria-label': label, title: label, onclick, ...props, kind: undefined }, icon(iconName));

let ids = 0;
/** A label over a control; the hint is its description, not part of its name. */
export function field(label, control, hint) {
  control.id ||= `f${++ids}`;
  if (hint) control.setAttribute('aria-describedby', `${control.id}-hint`);
  return h('div', { class: 'field' }, h('label', { for: control.id }, label), control, hint && h('small', { id: `${control.id}-hint` }, hint));
}

/** Religious text must stay as typed: no spelling help of any kind. */
export const asTyped = { spellcheck: 'false', autocomplete: 'off', autocorrect: 'off', autocapitalize: 'off', dir: 'auto' };

export const notice = (text, { danger = false } = {}, ...more) =>
  h('div', { class: `notice ${danger ? 'danger' : ''}` }, icon(danger ? 'warning' : 'check-circle'), h('div', { class: 'grow' }, text, ...more));

let toastTimer;
export function toast(text, bad = false) {
  const box = document.getElementById('toast');
  box.replaceChildren(h('p', { class: bad ? 'bad' : '' }, text));
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => box.replaceChildren(), 4000);
}

export const fail = (e) => toast(errorText(e), true);

/** A modal form. Resolves with the values of the named fields, or null. */
export function ask(title, { fields = [], ok = t('yes'), danger = false, alt } = {}) {
  return new Promise((resolve) => {
    const done = (value) => {
      dialog.close();
      dialog.remove();
      resolve(value);
    };
    const form = h(
      'form',
      {
        onsubmit: (e) => {
          e.preventDefault();
          done(Object.fromEntries(new FormData(form)));
        },
      },
      h('h2', {}, title),
      ...fields,
      h('div', { class: 'row' }, ...[button(t('cancel'), () => done(null), { kind: 'quiet' }),
        // A second way forward, told apart from giving up.
        alt && button(alt, () => done({ alt: true })),
        button(ok, null, { kind: danger ? 'danger' : 'primary', type: 'submit' })].filter(Boolean)),
    );
    const dialog = h('dialog', { oncancel: (e) => { e.preventDefault(); done(null); } }, form);
    document.body.append(dialog);
    dialog.showModal();
  });
}

export function theme() {
  return localStorage.getItem('theme') ?? (matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light');
}

export function applyTheme(value) {
  if (value) localStorage.setItem('theme', value);
  document.documentElement.dataset.theme = theme();
}
