// What the owner tells the app: messages, switches, the newest versions and the Hijri correction.
import { api } from './api.js';
import { errorText, lang, number, t } from './i18n.js';
import { render } from './main.js';
import { ask, button, fail, field, h, icon, notice, toast } from './ui.js';

const CAIRO = 'Africa/Cairo';
const FEATURES = ['recitations', 'library', 'adhan', 'submissions'];
const SCREENS = ['home', 'adhkar', 'saved', 'memorize', 'prayer', 'qibla', 'tasbih', 'myWird', 'reminders', 'settings', 'progress', 'onlineLibrary'];
const COUNTRIES = ['EGY', 'SAU', 'ARE', 'KWT', 'QAT', 'BHR', 'OMN', 'JOR', 'PSX', 'LBN', 'SYR', 'IRQ', 'YEM', 'SDN', 'LBY', 'TUN', 'DZA', 'MAR', 'TUR', 'USA', 'CAN', 'GBR', 'FRA', 'DEU'];

const locale = () => (lang === 'ar' ? 'ar-EG' : 'en-GB');
export const cairoTime = (iso) => new Intl.DateTimeFormat(locale(), { dateStyle: 'medium', timeStyle: 'short', timeZone: CAIRO }).format(new Date(iso));

/** "2027-02-01T09:30" of a moment, on a clock in Cairo. */
export function cairoInput(ms) {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat('en-CA', { timeZone: CAIRO, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit', hourCycle: 'h23' })
      .formatToParts(ms)
      .map((p) => [p.type, p.value]),
  );
  return `${parts.year}-${parts.month}-${parts.day}T${parts.hour}:${parts.minute}`;
}

/** The moment at which a clock in Cairo shows [value]; '' stays ''. */
export function fromCairo(value) {
  if (!value) return '';
  const wall = Date.parse(`${value}Z`);
  const offset = (ms) => Date.parse(`${cairoInput(ms)}Z`) - Math.floor(ms / 60000) * 60000;
  return new Date(wall - offset(wall - offset(wall))).toISOString();
}

/** 23:00 to 07:00 in Cairo: the server sends then too, the dashboard only asks. */
const isQuiet = (ms) => {
  const hour = Number(cairoInput(ms).slice(11, 13));
  return hour >= 23 || hour < 7;
};

/** The first 07:00 in Cairo after [ms]. */
function morningAfter(ms) {
  const wall = cairoInput(ms);
  const day = Number(wall.slice(11, 13)) >= 7 ? cairoInput(ms + 86400_000).slice(0, 10) : wall.slice(0, 10);
  return fromCairo(`${day}T07:00`);
}

export const tabs = (current) =>
  h('div', { class: 'chips' }, [['messages', 'messages'], ['switches', 'switches'], ['hijri', 'hijri'], ['popular', 'popular'], ['reciters', 'reciters']].map(([to, label]) =>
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

/** The status of Google or of the server in plain words, with the code for who wants it. */
function reason(code) {
  const known = { not_set_up: 'why_not_set_up', bad_key: 'why_bad_key', network: 'why_network', no_older_version: 'why_no_older_version', quiet_hours: 'why_quiet_hours' }[code];
  if (known) return t(known);
  const key = /^auth /.test(code) ? 'why_auth' : /^fcm (401|403|404)/.test(code) ? 'why_refused' : /^fcm (429|5)/.test(code) ? 'why_busy' : null;
  return key ? `${t(key)} [${code}]` : code;
}

const canSendAgain = (m) =>
  m.notify && !m.stoppedAt && Date.parse(m.endsAt) > Date.now() &&
  (m.pushState === 'off' || m.pushState === 'failed' || (m.pushState === 'sent' && Boolean(m.pushError)));

/** What came of the notification, as far as anyone can know. */
function pushLine(m) {
  if (!m.notify && !m.pushState) return null;
  const state = m.pushState;
  if (state === 'sent' && m.pushError) return t('push_partial', { at: cairoTime(m.pushAt), why: reason(m.pushError) });
  if (state === 'sent') return t('push_sent', { at: cairoTime(m.pushAt) });
  if (state === 'failed') return t('push_failed', { why: reason(m.pushError) });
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
    pushLine(m) && h('p', { class: m.pushState === 'failed' || m.pushState === 'off' || m.pushError ? 'result bad' : m.pushState === 'sent' ? 'result' : 'muted' }, pushLine(m)),
    (m.sends > 0 || m.tests > 0) && h('p', { class: 'muted' }, t('sentCounts', { s: number(m.sends), t: number(m.tests) })),
    h('p', { class: 'muted' }, t('madeBy', { a: m.createdBy, e: m.updatedBy }), m.stoppedBy && ` · ${t('stoppedBy', { a: m.stoppedBy })}`),
    actions.length > 0 && h('div', { class: 'row' }, actions));
}

function showResult(m) {
  if (m.pushState === 'failed') return toast(t('push_failed', { why: reason(m.pushError) }), true);
  if (m.pushState === 'sent') {
    return toast(m.pushError ? t('push_partial', { at: cairoTime(m.pushAt), why: reason(m.pushError) }) : t('push_justSent', { at: cairoTime(m.pushAt) }), Boolean(m.pushError));
  }
  return toast(m.notify ? t(`push_${m.pushState || 'none'}`) : t('done'), m.pushState === 'off');
}

/** The button that tries the key with Google, and what it found. */
function connection(push) {
  const found = h('div', { class: 'stack', role: 'status' });
  const check = async () => {
    found.replaceChildren(h('p', { class: 'muted' }, t('working')));
    try {
      const result = await api('push-check', { method: 'POST', json: {} });
      const bad = result.steps.find((s) => !s.ok);
      found.replaceChildren(
        h('ol', { class: 'steps' }, result.steps.map((s) =>
          h('li', { class: s.ok ? 'ok' : 'bad' }, icon(s.ok ? 'check-circle' : 'warning'), h('span', {}, t(`ck_${s.id}`), s.detail && !s.ok ? ` [${s.detail}]` : '')))),
        notice(bad ? t(`fix_${bad.id}`, { p: bad.detail }) : t('checkOk'), { danger: Boolean(bad) }));
    } catch (e) {
      found.replaceChildren();
      fail(e);
    }
  };
  return h('section', { class: 'card stack' },
    !push.ready && notice(t(push.problem === 'missing' ? 'pushProblem_missing' : 'pushProblem_broken'), { danger: true }),
    button(t('checkPush'), check, { iconName: 'check-circle' }),
    found);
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
    const again = async () => {
      const partial = m.pushState === 'sent';
      const quiet = Date.parse(m.startsAt) <= Date.now() && isQuiet(Date.now());
      const question = t(partial ? 'sendRestConfirm' : 'sendAgainConfirm', { title: m.titleAr });
      const yes = await ask(question, {
        ok: t(quiet ? 'sendNow' : 'sendIt'),
        alt: quiet ? t('waitMorning') : undefined,
        fields: [...(quiet ? [notice(t('quietNow'), { danger: true })] : []), h('p', { class: 'muted' }, t('whoGets'))],
      });
      // Waiting for the morning is not pressing now.
      if (!yes || yes.alt) return;
      try {
        showResult((await api(`messages/${m.id}/push`, { method: 'POST', json: {} })).message);
      } catch (e) {
        fail(e);
      }
      render();
    };
    return messageRow(m, [
      canSendAgain(m) && button(t('sendAgain'), again, { kind: 'primary', iconName: 'device-mobile' }),
      open && h('a', { class: 'button', href: `#/compose?id=${m.id}` }, t('edit')),
      open && button(t('stopNow'), stop, { kind: 'danger' }),
      h('a', { class: 'button quiet', href: `#/compose?from=${m.id}` }, t('copyAsNew')),
    ].filter(Boolean));
  });
  return [
    heading(t('messages'), h('a', { class: 'button primary', href: '#/compose' }, icon('plus'), h('span', {}, t('newMessage')))),
    tabs('messages'),
    connection(data.push),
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

  const night = h('div', {});
  let tested = 0;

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
    const due = Math.max(v.startsAt ? Date.parse(v.startsAt) : Date.now(), Date.now());
    night.replaceChildren(...(v.notify && isQuiet(due) ? [notice(t(due > Date.now() + 60_000 ? 'quietThen' : 'quietNow'), { danger: true })] : []));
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
    let v = values();
    // A message that was already sent sends nothing again when it is saved.
    const sends = v.notify && !['sent', 'failed', 'sending'].includes(editing?.pushState ?? '');
    const due = Math.max(Date.parse(v.startsAt || editing?.startsAt || new Date().toISOString()), Date.now());
    if (sends && isQuiet(due)) {
      const later = due > Date.now() + 60_000;
      const choice = await ask(t(later ? 'quietThen' : 'quietNow'), { ok: t(later ? 'sendThen' : 'sendNow'), alt: t('waitMorning') });
      if (!choice) return;
      if (choice.alt) {
        starts.value = cairoInput(Date.parse(morningAfter(due)));
        draw();
        v = values();
      }
    }
    if (v.notify) {
      const when = v.startsAt || (editing && keptStart) ? cairoTime(v.startsAt || editing.startsAt) : t('atOnce');
      const yes = await ask(t('confirmNotification'), {
        ok: t('sendIt'),
        fields: [
          h('p', {}, h('b', {}, t('title')), `: ${v.titleAr}`),
          h('p', {}, h('b', {}, t('audience')), `: ${audience(v)}`),
          h('p', {}, h('b', {}, t('timeCairo')), `: ${when}`),
          h('p', { class: 'muted' }, t('whoGets')),
          h('p', { class: 'muted' }, t('deliveryNote')),
        ],
      });
      if (!yes) return;
      v.confirm = { title: v.titleAr, platform: v.platform, startsAt: v.startsAt };
    }
    try {
      const done = editing
        ? await api(`messages/${editing.id}`, { method: 'PUT', json: { ...v, baseUpdatedAt: editing.updatedAt } })
        : await api('messages', { method: 'POST', json: { ...v, tested } });
      showResult(done.message);
      location.hash = '#/messages';
    } catch (err) {
      failed(err);
    }
  };

  const test = async () => {
    error.replaceChildren();
    try {
      await api('messages/test', { method: 'POST', json: { ...values(), id: editing?.id } });
      tested++;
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
      night,
      config.latest.android && h('p', { class: 'muted' }, t('latestNow', { a: config.latest.android, i: config.latest.ios || '-' })),
      error,
      h('p', { class: 'muted' }, t('whoGets')),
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
