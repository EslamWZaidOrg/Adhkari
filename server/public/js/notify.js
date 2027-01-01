// The notification that tells the people of newly published items (server/src/announce.ts).
import { cairoTime } from './app.js';
import { t } from './i18n.js';
import { field, h } from './ui.js';

// The words go to phones, which are Arabic first: not in the language of the dashboard.
export const newsText = (title) => (title ? `جديد في المكتبة: ${title}` : 'فيه جديد في المكتبة').slice(0, 150);

/** Whether the people were told of [item] or are being told now. */
export const told = (item) => ['sending', 'sent'].includes(item?.push?.state);

/** The tick and the words, ticked at first. */
export function notifyFields(text) {
  const tick = h('input', { type: 'checkbox', name: 'tell', checked: true });
  const words = h('input', { type: 'text', name: 'words', maxlength: 150, dir: 'auto', value: text });
  tick.addEventListener('change', () => { words.disabled = !tick.checked; });
  return { nodes: [h('label', { class: 'check' }, tick, h('span', {}, t('tellPeople'))), field(t('tellWords'), words, t('tellHint'))], tick, words };
}

/** What to send to the server: nothing when unticked or empty. */
export const notifyOf = (ticked, words) => (ticked && words?.trim() ? { text: words.trim() } : undefined);

export function newsLine(push) {
  if (!push) return null;
  if (push.state === 'sent') return t('push_sent', { at: cairoTime(push.at) });
  if (push.state === 'failed') return t('push_failed', { why: push.error });
  if (push.state === 'waiting') return t('push_pending');
  return t(`push_${push.state}`);
}
