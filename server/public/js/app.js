// What the owner tells the app: messages, switches, the newest versions and the Hijri correction.
import { api } from './api.js';
import { errorText, lang, number, t } from './i18n.js';
import { render } from './main.js';
import { ask, button, fail, field, h, icon, notice, toast } from './ui.js';

const CAIRO = 'Africa/Cairo';
const FEATURES = ['recitations', 'library', 'adhan'];
const SCREENS = ['home', 'adhkar', 'saved', 'memorize', 'prayer', 'qibla', 'tasbih', 'myWird', 'reminders', 'settings', 'progress', 'onlineLibrary'];
const COUNTRIES = ['EGY', 'SAU', 'ARE', 'KWT', 'QAT', 'BHR', 'OMN', 'JOR', 'PSX', 'LBN', 'SYR', 'IRQ', 'YEM', 'SDN', 'LBY', 'TUN', 'DZA', 'MAR', 'TUR', 'USA', 'CAN', 'GBR', 'FRA', 'DEU'];

const locale = () => (lang === 'ar' ? 'ar-EG' : 'en-GB');
const cairoTime = (iso) => new Intl.DateTimeFormat(locale(), { dateStyle: 'medium', timeStyle: 'short', timeZone: CAIRO }).format(new Date(iso));

/** "2027-02-01T09:30" of a moment, on a clock in Cairo. */
function cairoInput(ms) {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat('en-CA', { timeZone: CAIRO, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hourCycle: 'h23' })
      .formatToParts(ms)
      .map((p) => [p.type, p.value]),
  );
  return `${parts.year}-${parts.month}-${parts.day}T${parts.hour}:${parts.minute}`;
}

/** The moment at which a clock in Cairo shows [value]; '' stays ''. */
function fromCairo(value) {
  if (!value) return '';
  const wall = Date.parse(`${value}Z`);
  const offset = (ms) => Date.parse(`${cairoInput(ms)}Z`) - Math.floor(ms / 60000) * 60000;
  return new Date(wall - offset(wall - offset(wall))).toISOString();
}

const tabs = (current) =>
  h('div', { class: 'chips' }, [['messages', 'messages'], ['switches', 'switches'], ['hijri', 'hijri']].map(([to, label]) =>
    h('a', { class: 'chip link', href: `#/${to}`, 'aria-current': current === to ? 'page' : null }, t(label))));

const heading = (text, ...actions) => h('div', { class: 'row spread' }, h('h1', {}, text), ...actions);

export function messageState(m, at = Date.now()) {
  if (m.stoppedAt) return 'stopped';
  if (Date.parse(m.endsAt) <= at) return 'ended';
  return Date.parse(m.startsAt) > at ? 'scheduled' : 'live';
}

const audience = (m) =>
  [t(`to_${m.platform}`), m.minVersion && t('fromVersion', { v: m.minVersion }), m.maxVersion && t('toVersion', { v: m.maxVersion }), m.belowVersion && t('belowVersion', { v: m.belowVersion })]
    .filter(Boolean)
    .join(' · ');

/** What came of the notification, as far as anyone can know. */
function pushLine(m) {
  if (!m.notify && !m.pushState) return null;
  const state = m.pushState;
  if (state === 'sent' && m.pushError) return t('push_partial', { at: cairoTime(m.pushAt), why: m.pushError });
  if (state === 'sent') return t('push_sent', { at: cairoTime(m.pushAt) });
  if (state === 'failed') return t('push_failed', { why: m.pushError });
  return t(`push_${state || 'none'}`);
}

export function messageRow(m, actions = []) {
  const state = messageState(m);
  return h('li', { class: 'card stack message' },
    h('div', {},
      h('h3', {}, h('bdi', {}, m.titleAr)),
      h('div', { class: 'row' },
        h('span', { class: `tag ${state === 'live' ? 'published' : state === 'scheduled' ? 'draft' : ''}` }, t(`m_${state}`)),
        h('span', { class: 'tag' }, t(`kind_${m.kind}`)),
        m.notify && h('span', { class: 'tag' }, t('withNotification')))),
    h('p', { class: 'muted' }, `${audience(m)} · ${cairoTime(m.startsAt)} ← ${cairoTime(m.endsAt)}`),
    pushLine(m) && h('p', { class: 'muted' }, pushLine(m)),
    h('p', { class: 'muted' }, t('madeBy', { a: m.createdBy, e: m.updatedBy }), m.stoppedBy && ` · ${t('stoppedBy', { a: m.stoppedBy })}`),
    actions.length > 0 && h('div', { class: 'row' }, actions));
}

export async function messagesView() {
  const data = await api('messages');
  const order = { live: 0, scheduled: 1, ended: 2, stopped: 2 };
  const rows = [...data.messages].sort((a, b) => order[messageState(a)] - order[messageState(b)]).map((m) => {
    const state = messageState(m);
    const open = state === 'live' || state === 'scheduled';
    const stop = async () => {
      if (!(await ask(t('confirmStop'), { danger: true, ok: t('stopNow') }))) return;
      try {
        await api(`messages/${m.id}/stop`, { method: 'POST', json: {} });
        toast(t('done'));
      } catch (e) {
        fail(e);
      }
      render();
    };
    return messageRow(m, [
      open && h('a', { class: 'button', href: `#/compose?id=${m.id}` }, t('edit')),
      open && button(t('stopNow'), stop, { kind: 'danger' }),
      h('a', { class: 'button quiet', href: `#/compose?from=${m.id}` }, t('copyAsNew')),
    ].filter(Boolean));
  });
  return [
    heading(t('messages'), h('a', { class: 'button primary', href: '#/compose' }, icon('plus'), h('span', {}, t('newMessage')))),
    tabs('messages'),
    !data.push.ready && notice(t('pushNotReady'), { danger: true }),
    rows.length ? h('ul', { class: 'list' }, rows) : h('div', { class: 'empty' }, icon('device-mobile'), h('p', {}, t('noMessages'))),
  ];
}

export async function composeView({ params }) {
  const [data, config] = await Promise.all([api('messages'), api('app')]);
  const editing = data.messages.find((m) => m.id === params.get('id'));
  const source = editing ?? data.messages.find((m) => m.id === params.get('from'));
  const announce = params.get('announce');
  const announced = params.get('version');
  const day = 86400_000;
  const prefill = announce
    ? { kind: 'update', platform: announce, belowVersion: announced, action: { type: 'store' }, religious: false, notify: true,
        titleAr: 'فيه تحديث جديد للتطبيق', bodyAr: 'حدّث من المتجر علشان توصلك المميزات الجديدة.', titleEn: 'A new version is out', bodyEn: 'Update from the store to get what is new.' }
    : {};
  const m = { kind: 'news', platform: 'all', religious: true, notify: false, titleAr: '', bodyAr: '', titleEn: '', bodyEn: '', minVersion: '', maxVersion: '', belowVersion: '', source: '', reviewedBy: '', action: null, ...prefill, ...source };

  const text = (name, max, dir) => h('input', { type: 'text', name, maxlength: max, dir, value: m[name] });
  const area = (name, max, dir) => h('textarea', { name, maxlength: max, dir }, m[name]);
  const select = (name, value, options) => h('select', { name, value }, options.map(([v, label]) => h('option', { value: v }, label)));
  const checkbox = (name, checked) => h('input', { type: 'checkbox', name, checked });
  const check = (box, label) => h('label', { class: 'check' }, box, h('span', {}, label));

  const titleAr = text('titleAr', 60, 'rtl');
  const bodyAr = area('bodyAr', 300, 'rtl');
  const titleEn = text('titleEn', 60, 'ltr');
  const bodyEn = area('bodyEn', 300, 'ltr');
  const kind = select('kind', m.kind, ['news', 'update', 'season'].map((k) => [k, t(`kind_${k}`)]));
  const platform = select('platform', m.platform, ['all', 'android', 'ios'].map((p) => [p, t(`to_${p}`)]));
  const version = (name) => h('input', { type: 'text', name, dir: 'ltr', inputmode: 'decimal', placeholder: '1.11.0', value: m[name] });
  const minVersion = version('minVersion');
  const maxVersion = version('maxVersion');
  const belowVersion = version('belowVersion');
  const now = Date.now();
  const keptStart = editing ? cairoInput(Date.parse(editing.startsAt)) : '';
  const starts = h('input', { type: 'datetime-local', value: keptStart });
  const ends = h('input', { type: 'datetime-local', required: true, value: cairoInput(editing ? Date.parse(editing.endsAt) : now + 3 * day) });
  const actionType = select('actionType', m.action?.type ?? '', [['', t('noAction')], ['screen', t('actionScreen')], ['item', t('actionItem')], ['store', t('actionStore')]]);
  const screen = select('screen', m.action?.type === 'screen' ? m.action.value : 'home', SCREENS.map((s) => [s, t(`screen_${s}`)]));
  const items = (await api('items?state=published')).items;
  const item = select('item', m.action?.type === 'item' ? m.action.value : items[0]?.id, items.map((i) => [i.id, i.title]));
  const notify = checkbox('notify', m.notify);
  const religious = checkbox('religious', m.religious);
  const sourceText = text('source', 300, 'auto');
  const reviewedBy = text('reviewedBy', 100, 'auto');
  const reviewed = checkbox('reviewConfirmed', false);

  const screenField = field(t('screen'), screen);
  const itemField = field(t('libraryItem'), item);
  const religiousFields = h('div', { class: 'stack' }, field(t('source'), sourceText, t('sourceHint')), field(t('reviewedBy'), reviewedBy), check(reviewed, t('confirmReview')));
  const error = h('div', { role: 'alert' });
  const preview = h('div', { class: 'stack' });

  const values = () => ({
    kind: kind.value,
    titleAr: titleAr.value.trim(),
    bodyAr: bodyAr.value.trim(),
    titleEn: titleEn.value.trim(),
    bodyEn: bodyEn.value.trim(),
    platform: platform.value,
    minVersion: minVersion.value.trim(),
    maxVersion: maxVersion.value.trim(),
    belowVersion: belowVersion.value.trim(),
    // Empty is "now"; a start that was not touched is not sent again.
    startsAt: starts.value === keptStart ? '' : fromCairo(starts.value),
    endsAt: fromCairo(ends.value),
    notify: notify.checked,
    action: actionType.value ? { type: actionType.value, value: actionType.value === 'screen' ? screen.value : actionType.value === 'item' ? item.value : undefined } : null,
    religious: religious.checked,
    source: sourceText.value.trim(),
    reviewedBy: reviewedBy.value.trim(),
    reviewConfirmed: reviewed.checked,
  });

  function draw() {
    const v = values();
    screenField.hidden = actionType.value !== 'screen';
    itemField.hidden = actionType.value !== 'item';
    religiousFields.hidden = !religious.checked;
    const words = (cls, dir) => [
      h('b', { dir }, v.titleAr || t('title')),
      h('p', { class: cls, dir }, v.bodyAr || t('messageBody')),
    ];
    // Unlike h(), replaceChildren writes a "false" out.
    preview.replaceChildren(...[
      v.notify && h('div', {}, h('h3', {}, t('previewNotification')), h('div', { class: 'card shade' }, h('small', { class: 'muted' }, 'أذكاري'), ...words('clip', 'rtl'))),
      h('div', {}, h('h3', {}, t('previewCard')), h('div', { class: 'card' }, ...words('cell', 'rtl'),
        v.religious && v.source && h('p', { class: 'muted', dir: 'auto' }, v.source),
        v.action && h('b', { class: 'gold' }, t(`open_${v.action.type}`)))),
      ...(v.titleEn ? [h('div', { class: 'card' }, h('b', { dir: 'ltr' }, v.titleEn), h('p', { class: 'cell', dir: 'ltr' }, v.bodyEn))] : []),
    ].filter(Boolean));
  }

  const failed = (e) => {
    const missing = e.data?.missing?.map((k) => t(`miss_${k}`)).join('، ');
    const why = e.data?.reason ? ` ${e.data.reason}` : '';
    error.replaceChildren(h('div', { class: 'notice danger' }, icon('warning'), h('span', {}, missing ? `${t('cannotPublish')} ${missing}` : `${errorText(e)}${why}`)));
    error.scrollIntoView({ block: 'center' });
  };

  const submit = async (e) => {
    e.preventDefault();
    error.replaceChildren();
    const v = values();
    if (v.notify) {
      const when = v.startsAt || (editing && keptStart) ? cairoTime(v.startsAt || editing.startsAt) : t('atOnce');
      const yes = await ask(t('confirmNotification'), {
        ok: t('sendIt'),
        fields: [
          h('p', {}, h('b', {}, t('title')), `: ${v.titleAr}`),
          h('p', {}, h('b', {}, t('audience')), `: ${audience(v)}`),
          h('p', {}, h('b', {}, t('timeCairo')), `: ${when}`),
          h('p', { class: 'muted' }, t('deliveryNote')),
        ],
      });
      if (!yes) return;
      v.confirm = { title: v.titleAr, platform: v.platform, startsAt: v.startsAt };
    }
    try {
      const done = editing
        ? await api(`messages/${editing.id}`, { method: 'PUT', json: { ...v, baseUpdatedAt: editing.updatedAt } })
        : await api('messages', { method: 'POST', json: v });
      toast(done.message.pushState === 'failed' ? t('push_failed', { why: done.message.pushError }) : t('done'), done.message.pushState === 'failed');
      location.hash = '#/messages';
    } catch (err) {
      failed(err);
    }
  };

  const test = async () => {
    error.replaceChildren();
    try {
      await api('messages/test', { method: 'POST', json: values() });
      toast(t('testAccepted'));
    } catch (err) {
      failed(err);
    }
  };

  const form = h('form', { class: 'stack', onsubmit: submit, oninput: draw, onchange: draw },
    h('section', { class: 'card stack' },
      field(t('kindLabel'), kind),
      field(t('titleArabic'), titleAr),
      field(t('bodyArabic'), bodyAr),
      field(t('titleEnglish'), titleEn, t('englishHint')),
      field(t('bodyEnglish'), bodyEn),
      check(religious, t('religious')),
      religiousFields),
    h('section', { class: 'card stack' },
      field(t('audience'), platform),
      h('details', { open: Boolean(m.minVersion || m.maxVersion || m.belowVersion) }, h('summary', {}, t('versionLimits')),
        h('div', { class: 'stack' }, field(t('minVersion'), minVersion), field(t('maxVersion'), maxVersion), field(t('belowVersionLabel'), belowVersion, t('versionPushHint')))),
      field(t('startsAt'), starts, t('startsHint')),
      field(t('endsAt'), ends),
      field(t('actionLabel'), actionType),
      screenField,
      itemField),
    h('section', { class: 'card stack' },
      check(notify, t('alsoNotify')),
      h('p', { class: 'muted' }, t('deliveryNote')),
      !data.push.ready && notice(t('pushNotReady'), { danger: true }),
      h('p', { class: 'muted' }, t('oneADayNote')),
      config.latest.android && h('p', { class: 'muted' }, t('latestNow', { a: config.latest.android, i: config.latest.ios || '-' })),
      error,
      button(editing ? t('save') : t('sendMessage'), null, { kind: 'primary wide', type: 'submit' }),
      data.push.ready && button(t('sendTest'), test, { kind: 'wide', iconName: 'device-mobile' })));
  draw();
  return [
    heading(editing ? t('editMessage') : t('newMessage'), h('a', { class: 'button quiet', href: '#/messages' }, t('back'))),
    h('div', { class: 'columns stack' }, form, preview),
  ];
}

export async function switchesView() {
  const config = await api('app');
  const rows = FEATURES.map((feature) => {
    const kept = config.switches[feature] ?? { on: true, reasonAr: '', reasonEn: '' };
    const on = h('input', { type: 'checkbox', checked: kept.on });
    const reasonAr = h('input', { type: 'text', maxlength: 120, dir: 'rtl', value: kept.reasonAr });
    const reasonEn = h('input', { type: 'text', maxlength: 120, dir: 'ltr', value: kept.reasonEn });
    const reasons = h('div', { class: 'stack' }, field(t('reasonArabic'), reasonAr, t('reasonHint')), field(t('reasonEnglish'), reasonEn));
    reasons.hidden = kept.on;
    on.addEventListener('change', () => (reasons.hidden = on.checked));
    return {
      feature,
      value: () => ({ on: on.checked, reasonAr: reasonAr.value.trim(), reasonEn: reasonEn.value.trim() }),
      element: h('section', { class: 'card stack' }, h('h2', {}, t(`f_${feature}`)), h('label', { class: 'check' }, on, h('span', {}, t('working_on'))), reasons),
    };
  });
  const save = async () => {
    const switches = Object.fromEntries(rows.map((r) => [r.feature, r.value()]));
    const off = rows.filter((r) => !switches[r.feature].on).map((r) => t(`f_${r.feature}`));
    if (off.length && !(await ask(t('confirmOff'), { danger: true, fields: [h('p', {}, off.join('، '))] }))) return;
    try {
      await api('app/switches', { method: 'PUT', json: { switches } });
      toast(t('done'));
    } catch (e) {
      fail(e);
    }
  };

  const version = (p) => h('input', { type: 'text', dir: 'ltr', inputmode: 'decimal', placeholder: '1.11.0', value: config.latest[p] });
  const inputs = { android: version('android'), ios: version('ios') };
  const saveLatest = async () => {
    await api('app/latest', { method: 'PUT', json: { android: inputs.android.value.trim(), ios: inputs.ios.value.trim() } });
  };
  const announce = (p) => async () => {
    if (!inputs[p].value.trim()) return toast(t('needVersion'), true);
    try {
      await saveLatest();
      location.hash = `#/compose?announce=${p}&version=${encodeURIComponent(inputs[p].value.trim())}`;
    } catch (e) {
      fail(e);
    }
  };
  return [
    heading(t('switches')),
    tabs('switches'),
    h('p', { class: 'muted' }, t('switchesNote')),
    ...rows.map((r) => r.element),
    button(t('saveSwitches'), save, { kind: 'primary' }),
    h('section', { class: 'card stack' }, h('h2', {}, t('latestVersions')), h('p', { class: 'muted' }, t('latestNote')),
      field('Android', inputs.android),
      button(t('announceAndroid'), announce('android')),
      field('iPhone', inputs.ios),
      button(t('announceIos'), announce('ios')),
      button(t('saveVersions'), async () => {
        try {
          await saveLatest();
          toast(t('done'));
        } catch (e) {
          fail(e);
        }
      }, { kind: 'primary' }),
      h('p', { class: 'muted' }, t('knownVersions', { a: config.versions.android.join(', ') || '-', i: config.versions.ios.join(', ') || '-' }))),
  ];
}

const hijriParts = (ms) =>
  Object.fromEntries(
    new Intl.DateTimeFormat('en-US-u-ca-islamic-umalqura', { timeZone: CAIRO, year: 'numeric', month: 'numeric', day: 'numeric' })
      .formatToParts(ms)
      .map((p) => [p.type, parseInt(p.value, 10)]),
  );
const hijriText = (ms) =>
  new Intl.DateTimeFormat(`${lang === 'ar' ? 'ar-EG' : 'en-GB'}-u-ca-islamic-umalqura`, { timeZone: CAIRO, day: 'numeric', month: 'long', year: 'numeric' }).format(ms);
/** Ramadan, Shawwal or Dhul Hijja when it begins within two weeks or has just begun. */
function nearMonth(now) {
  for (let i = -2; i <= 14; i++) {
    const day = hijriParts(now + i * 86400_000);
    if (day.day === 1 && [9, 10, 12].includes(day.month)) return day;
  }
  return null;
}
const monthName = (month) => t(`month_${month}`);
const countryName = (code) => t(`country_${code}`);
const signed = (days) => (days > 0 ? `+${number(days)}` : number(days));

export async function hijriView() {
  const config = await api('app');
  const near = nearMonth(Date.now());
  const today = near ?? hijriParts(Date.now());
  const save = async (hijri) => {
    try {
      await api('app/hijri', { method: 'PUT', json: { hijri } });
      toast(t('done'));
      render();
    } catch (e) {
      fail(e);
    }
  };
  const country = h('select', {}, COUNTRIES.map((c) => h('option', { value: c }, countryName(c))));
  const month = h('select', { value: String(today.month) }, Array.from({ length: 12 }, (_, i) => h('option', { value: String(i + 1) }, monthName(i + 1))));
  const year = h('input', { type: 'text', inputmode: 'numeric', dir: 'ltr', value: String(today.year) });
  const days = h('select', { value: '0' }, [-2, -1, 0, 1, 2].map((d) => h('option', { value: String(d) }, signed(d))));
  const example = h('p', { class: 'muted' });
  const draw = () => (example.textContent = t('hijriToday', { now: hijriText(Date.now()), then: hijriText(Date.now() + Number(days.value) * 86400_000) }));
  days.addEventListener('change', draw);
  draw();
  return [
    heading(t('hijri')),
    tabs('hijri'),
    h('p', { class: 'muted' }, t('hijriNote')),
    near && notice(t('hijriNear', { month: monthName(near.month) })),
    config.hijri.length
      ? h('ul', { class: 'list' }, config.hijri.map((c, i) =>
          h('li', { class: 'item category' },
            h('div', { class: 'grow' }, h('h3', {}, countryName(c.country)), h('div', { class: 'muted' }, `${monthName(c.month)} ${number(c.year).replace(/[,٬]/g, '')} · ${signed(c.days)}`)),
            button(t('remove_'), () => save(config.hijri.filter((_, j) => j !== i)), { kind: 'danger' }))))
      : h('p', { class: 'muted' }, t('noCorrections')),
    h('section', { class: 'card stack' }, h('h2', {}, t('addCorrection')),
      field(t('country'), country), field(t('hijriMonth'), month), field(t('hijriYear'), year), field(t('daysShift'), days), example,
      button(t('save'), () => {
        const next = { country: country.value, month: Number(month.value), year: Number(year.value), days: Number(days.value) };
        const others = config.hijri.filter((c) => !(c.country === next.country && c.month === next.month && c.year === next.year));
        save([...others, next]);
      }, { kind: 'primary' })),
  ];
}
