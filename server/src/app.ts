// What the app asks for in GET /v1/app, and what only a manager may change: messages, switches,
// the Hijri correction and the newest versions. The request of the app carries nothing about it.
import type { Admin, Env } from './env';
import { history } from './history';
import { HttpError, json, now, readJson } from './http';
import { cached } from './public';
import { account, PushError, send, type Push } from './push';
import { cairoDay } from './stats';

export const KINDS = ['news', 'update', 'season'] as const;
export const PLATFORMS = ['all', 'android', 'ios'] as const;
/** The screens a message may open. The app has the same list and ignores any other. */
export const SCREENS = [
  'home', 'adhkar', 'saved', 'memorize', 'prayer', 'qibla', 'tasbih', 'myWird', 'reminders', 'settings',
  'progress', 'onlineLibrary',
] as const;
export const FEATURES = ['recitations', 'library', 'adhan', 'submissions'] as const;
export const LIMITS = { title: 60, body: 300, reason: 120, source: 300, reviewedBy: 100, days: 90, live: 10, versions: 60 };

const VERSION = /^\d{1,3}\.\d{1,3}\.\d{1,3}$/;
const MARKS = /[\ufd3e\ufd3f\ufdfa\ufdfb]/;

const invalid = (field: string, code = 'invalid') => new HttpError(422, code, { field });

function words(value: unknown, field: string, max: number, { lines = false, required = false } = {}): string {
  if (value === undefined || value === null) value = '';
  if (typeof value !== 'string') throw invalid(field);
  const s = value.replace(/\r\n?/g, '\n').trim();
  if (/[\u0000-\u0009\u000b-\u001f\u007f]/.test(s) || (!lines && s.includes('\n'))) throw invalid(field);
  if (s.length > max) throw invalid(field, 'too_long');
  if (required && !s) throw invalid(field, 'required');
  return s;
}

function version(value: unknown, field: string): string {
  if (value === undefined || value === null || value === '') return '';
  if (typeof value !== 'string' || !VERSION.test(value)) throw invalid(field, 'bad_version');
  return value;
}

export function compareVersions(a: string, b: string): number {
  const x = a.split('.').map(Number);
  const y = b.split('.').map(Number);
  for (let i = 0; i < 3; i++) if (x[i] !== y[i]) return x[i] - y[i];
  return 0;
}

export function oneOf<T extends string>(list: readonly T[], value: unknown, field: string): T {
  if (!list.includes(value as T)) throw invalid(field);
  return value as T;
}

/** The hour in Cairo, 0 to 23. */
export function cairoHour(at: number): number {
  return Number(new Intl.DateTimeFormat('en-GB', { timeZone: 'Africa/Cairo', hour: '2-digit', hourCycle: 'h23' }).format(at));
}

/** One planned just before the quiet hours, and picked up a run or two later, still goes. */
export const QUIET_GRACE_MS = 10 * 60_000;

/**
 * Released with push, so that "lower than" reaches them although they were never saved as the
 * newest. 1.10.1 had no push. Add every release here.
 */
export const RELEASED = { android: ['2.0.0'], ios: ['2.0.0'] };

/** No notification from 23:00 to 07:00 in Cairo. */
export function isQuiet(at: number): boolean {
  const hour = cairoHour(at);
  return hour >= 23 || hour < 7;
}

export interface Draft {
  kind: (typeof KINDS)[number];
  titleAr: string;
  bodyAr: string;
  titleEn: string;
  bodyEn: string;
  platform: (typeof PLATFORMS)[number];
  minVersion: string;
  maxVersion: string;
  belowVersion: string;
  startsAt: string;
  endsAt: string;
  notify: boolean;
  actionType: '' | 'screen' | 'item' | 'store';
  actionValue: string;
  religious: boolean;
  source: string;
  reviewedBy: string;
}

function instant(value: unknown, field: string): number {
  const at = typeof value === 'string' ? Date.parse(value) : NaN;
  if (Number.isNaN(at)) throw invalid(field);
  return at;
}

/** [previous] is the start a message already has, which an empty start keeps. */
export function parseMessage(input: Record<string, unknown>, at: number, previous?: string): Draft {
  const titleAr = words(input.titleAr, 'titleAr', LIMITS.title, { required: true });
  const bodyAr = words(input.bodyAr, 'bodyAr', LIMITS.body, { lines: true, required: true });
  const titleEn = words(input.titleEn, 'titleEn', LIMITS.title);
  const bodyEn = words(input.bodyEn, 'bodyEn', LIMITS.body, { lines: true });
  if (!titleEn !== !bodyEn) throw invalid(titleEn ? 'bodyEn' : 'titleEn', 'required');
  const startsAt = input.startsAt ? instant(input.startsAt, 'startsAt') : previous ? Date.parse(previous) : at;
  const endsAt = instant(input.endsAt, 'endsAt');
  if (endsAt <= startsAt || endsAt <= at) throw invalid('endsAt', 'ends_before_start');
  if (endsAt - startsAt > LIMITS.days * 86400_000) throw invalid('endsAt', 'too_far');
  const minVersion = version(input.minVersion, 'minVersion');
  const maxVersion = version(input.maxVersion, 'maxVersion');
  if (minVersion && maxVersion && compareVersions(minVersion, maxVersion) > 0) throw invalid('maxVersion');
  const action = (input.action ?? null) as { type?: unknown; value?: unknown } | null;
  let actionType: Draft['actionType'] = '';
  let actionValue = '';
  if (action) {
    actionType = oneOf(['screen', 'item', 'store'] as const, action.type, 'action');
    if (actionType === 'screen') actionValue = oneOf(SCREENS, action.value, 'action');
    if (actionType === 'item') {
      if (typeof action.value !== 'string' || !/^[A-Za-z0-9-]{1,64}$/.test(action.value)) throw invalid('action');
      actionValue = action.value;
    }
  }
  return {
    kind: oneOf(KINDS, input.kind, 'kind'),
    titleAr,
    bodyAr,
    titleEn,
    bodyEn,
    platform: oneOf(PLATFORMS, input.platform, 'platform'),
    minVersion,
    maxVersion,
    belowVersion: version(input.belowVersion, 'belowVersion'),
    startsAt: new Date(startsAt).toISOString(),
    endsAt: new Date(endsAt).toISOString(),
    notify: input.notify === true,
    actionType,
    actionValue,
    // As for the library: taken to hold religious text unless told otherwise.
    religious: input.religious !== false || MARKS.test(JSON.stringify([titleAr, bodyAr, titleEn, bodyEn])),
    source: words(input.source, 'source', LIMITS.source),
    reviewedBy: words(input.reviewedBy, 'reviewedBy', LIMITS.reviewedBy),
  };
}

async function checkDraft(env: Env, d: Draft, input: Record<string, unknown>) {
  if (d.actionType === 'item') {
    const found = await env.DB.prepare("SELECT 1 AS x FROM items WHERE id = ? AND state = 'published' AND deleted_at IS NULL")
      .bind(d.actionValue)
      .first();
    if (!found) throw invalid('action', 'unknown_item');
  }
  if (d.religious) {
    const missing = [
      ...(!d.source ? ['source'] : []),
      ...(!d.reviewedBy ? ['reviewedBy'] : []),
      ...(input.reviewConfirmed !== true ? ['review'] : []),
    ];
    if (missing.length) throw new HttpError(422, 'cannot_publish', { missing });
  }
}

/** The second confirmation of a notification repeats its title, audience and time. */
function checkConfirmed(d: Draft, input: Record<string, unknown>) {
  const confirm = (input.confirm ?? {}) as Record<string, unknown>;
  const same =
    confirm.title === d.titleAr && confirm.platform === d.platform && (confirm.startsAt ?? '') === (input.startsAt ?? '');
  if (!same) throw new HttpError(409, 'confirm_needed');
}

export interface MessageRow {
  id: string;
  kind: Draft['kind'];
  title_ar: string;
  body_ar: string;
  title_en: string;
  body_en: string;
  platform: Draft['platform'];
  min_version: string;
  max_version: string;
  below_version: string;
  starts_at: string;
  ends_at: string;
  notify: number;
  action_type: Draft['actionType'];
  action_value: string;
  religious: number;
  source: string;
  reviewed_by: string;
  notify_at: string | null;
  notify_day: string | null;
  push_state: string;
  push_at: string | null;
  push_error: string;
  stopped_at: string | null;
  stopped_by: string;
  created_at: string;
  created_by: string;
  updated_at: string;
  updated_by: string;
}

export const adminMessage = (r: MessageRow) => ({
  id: r.id,
  kind: r.kind,
  titleAr: r.title_ar,
  bodyAr: r.body_ar,
  titleEn: r.title_en,
  bodyEn: r.body_en,
  platform: r.platform,
  minVersion: r.min_version,
  maxVersion: r.max_version,
  belowVersion: r.below_version,
  startsAt: r.starts_at,
  endsAt: r.ends_at,
  notify: r.notify === 1,
  action: r.action_type ? { type: r.action_type, value: r.action_value } : null,
  religious: r.religious === 1,
  source: r.source,
  reviewedBy: r.reviewed_by,
  notifyAt: r.notify_at,
  pushState: r.push_state,
  pushAt: r.push_at,
  pushError: r.push_error,
  stoppedAt: r.stopped_at,
  stoppedBy: r.stopped_by,
  createdAt: r.created_at,
  createdBy: r.created_by,
  updatedAt: r.updated_at,
  updatedBy: r.updated_by,
});

const find = async (env: Env, id: string) => {
  const row = await env.DB.prepare('SELECT * FROM messages WHERE id = ?').bind(id).first<MessageRow>();
  if (!row) throw new HttpError(404, 'not_found');
  return row;
};

const columns = (d: Draft) => [
  d.kind, d.titleAr, d.bodyAr, d.titleEn, d.bodyEn, d.platform, d.minVersion, d.maxVersion, d.belowVersion,
  d.startsAt, d.endsAt, d.notify ? 1 : 0, d.actionType, d.actionValue, d.religious ? 1 : 0, d.source, d.reviewedBy,
];
const NAMES = `kind, title_ar, body_ar, title_en, body_en, platform, min_version, max_version, below_version,
  starts_at, ends_at, notify, action_type, action_value, religious, source, reviewed_by`;

/** When [d] is due as a notification, unless it already was: then that stays as it was. */
function schedule(env: Env, d: Draft, row: MessageRow | null, at: number) {
  const sent = row !== null && (['sending', 'sent', 'failed'].includes(row.push_state) ||
    (row.notify_at !== null && Date.parse(row.notify_at) <= at));
  if (sent) return { notifyAt: row.notify_at, day: row.notify_day, state: row.push_state };
  if (!d.notify) return { notifyAt: null, day: null, state: '' };
  const due = Math.max(Date.parse(d.startsAt), at);
  if (isQuiet(due)) throw new HttpError(422, 'quiet_hours', { field: 'startsAt' });
  // Bounds by version have no topics; "lower than" has (see targets()).
  const state = d.minVersion || d.maxVersion ? 'unsupported' : account(env) ? 'pending' : 'off';
  return { notifyAt: new Date(due).toISOString(), day: cairoDay(due), state };
}

function oneADay(e: unknown): never {
  if (String(e).includes('notify_day')) throw new HttpError(409, 'one_a_day', { field: 'startsAt' });
  throw e;
}

export async function createMessage(env: Env, request: Request, admin: Admin, at = Date.now()) {
  const input = await readJson(request);
  const d = parseMessage(input, at);
  await checkDraft(env, d, input);
  if (d.notify) checkConfirmed(d, input);
  const s = schedule(env, d, null, at);
  const id = crypto.randomUUID();
  const time = new Date(at).toISOString();
  await env.DB.prepare(
    `INSERT INTO messages (id, ${NAMES}, notify_at, notify_day, push_state, created_at, created_by, updated_at, updated_by)
     VALUES (${Array(25).fill('?').join(', ')})`,
  )
    .bind(id, ...columns(d), s.notifyAt, s.day, s.state, time, admin.username, time, admin.username)
    .run()
    .catch(oneADay);
  await history(env, admin.username, 'msg_create', null, d.titleAr);
  await pushDue(env, at);
  return json({ message: adminMessage(await find(env, id)) }, 201);
}

export async function updateMessage(env: Env, request: Request, admin: Admin, id: string, at = Date.now()) {
  const input = await readJson(request);
  const row = await find(env, id);
  if (row.stopped_at) throw new HttpError(409, 'stopped');
  if (input.baseUpdatedAt !== row.updated_at) throw new HttpError(409, 'conflict_message');
  const d = parseMessage(input, at, row.starts_at);
  await checkDraft(env, d, input);
  if (d.notify) checkConfirmed(d, input);
  const s = schedule(env, d, row, at);
  // Not over a send that started meanwhile, which would send it twice.
  const done = await env.DB.prepare(
    `UPDATE messages SET (${NAMES}, notify_at, notify_day, push_state, updated_at, updated_by) =
       (${Array(22).fill('?').join(', ')}) WHERE id = ? AND push_state = ?`,
  )
    .bind(...columns(d), s.notifyAt, s.day, s.state, now(), admin.username, id, row.push_state)
    .run()
    .catch(oneADay);
  if (!done.meta.changes) throw new HttpError(409, 'conflict_message');
  await history(env, admin.username, 'msg_edit', null, d.titleAr);
  await pushDue(env, at);
  return json({ message: adminMessage(await find(env, id)) });
}

export async function stopMessage(env: Env, admin: Admin, id: string, at = Date.now()) {
  const row = await find(env, id);
  if (!row.stopped_at) {
    // One that was not yet due gives its day back.
    const waiting = row.notify_at !== null && Date.parse(row.notify_at) > at;
    await env.DB.prepare(
      `UPDATE messages SET stopped_at = ?1, stopped_by = ?2, updated_at = ?1, updated_by = ?2
       ${waiting ? ", notify_at = NULL, notify_day = NULL, push_state = ''" : ''} WHERE id = ?3`,
    )
      .bind(new Date(at).toISOString(), admin.username, id)
      .run();
    await history(env, admin.username, 'msg_stop', null, row.title_ar);
  }
  return json({ message: adminMessage(await find(env, id)) });
}

export async function listMessages(env: Env) {
  const { results } = await env.DB.prepare('SELECT * FROM messages ORDER BY created_at DESC, id LIMIT 100').all();
  return json({
    now: now(),
    today: cairoDay(),
    push: { ready: account(env) !== null },
    messages: (results as unknown as MessageRow[]).map(adminMessage),
  });
}

// Push.

/** The topics a message goes to, one send each: the app subscribes to the same names (push_topics.dart). */
export function targets(d: {
  platform: Draft['platform'];
  belowVersion: string;
  english: boolean;
}, versions: Record<'android' | 'ios', string[]>): { lang: 'ar' | 'en'; condition: string }[] {
  const langs = d.english ? (['ar', 'en'] as const) : (['ar'] as const);
  const platforms = d.platform === 'all' ? (['android', 'ios'] as const) : [d.platform];
  if (!d.belowVersion) {
    const base = `'${d.platform}' in topics`;
    return langs.map((lang) => ({ lang, condition: d.english ? `${base} && 'lang-${lang}' in topics` : base }));
  }
  // No "not" in a condition: the older versions are named, at most five in one send. A phone is in
  // one of these topics only, so nobody hears it twice.
  return (['ar', 'en'] as const).flatMap((lang) => {
    const names = platforms.flatMap((p) =>
      versions[p].filter((v) => compareVersions(v, d.belowVersion) < 0).map((v) => `'ver-${p}-${lang}-${v}' in topics`),
    );
    return Array.from({ length: Math.ceil(names.length / 5) }, (_, i) => ({
      lang: d.english ? lang : ('ar' as const),
      condition: names.slice(i * 5, i * 5 + 5).join(' || '),
    }));
  });
}

const actionText = (type: string, value: string) => (type ? `${type}:${value}` : '');

// Only the words of PushError are kept: anything else could repeat a request.
const why = (e: unknown) => (e instanceof PushError ? e.message : 'network');

/**
 * Throws when nothing went out. Returns '' or, when only some sends went through, what the first
 * failure was: the phones of the others have the notification, so it counts as sent.
 */
async function deliver(env: Env, row: MessageRow, at: number): Promise<string> {
  const a = account(env);
  if (!a) throw new PushError('not_set_up');
  if (isQuiet(at) && at - Date.parse(row.notify_at ?? '') > QUIET_GRACE_MS) throw new PushError('quiet_hours');
  const list = targets(
    { platform: row.platform, belowVersion: row.below_version, english: row.title_en !== '' },
    (await config(env)).versions,
  );
  if (!list.length) throw new PushError('no_older_version');
  let sent = 0;
  let error = '';
  for (const target of list) {
    const en = target.lang === 'en';
    const push: Push = {
      condition: target.condition,
      title: en ? row.title_en : row.title_ar,
      body: en ? row.body_en : row.body_ar,
      id: row.id,
      action: actionText(row.action_type, row.action_value),
      until: Date.parse(row.ends_at),
    };
    try {
      await send(a, push, at);
      sent++;
    } catch (e) {
      error ||= why(e);
    }
  }
  if (!sent) throw new PushError(error);
  return error;
}

/**
 * Sends what is due. Each row is claimed first, so that two runs never send it twice, and a failed
 * one is not tried again: the card still reaches the app, which may then notify by itself.
 */
export async function pushDue(env: Env, at = Date.now()) {
  const due = await env.DB.prepare(
    `UPDATE messages SET push_state = 'sending'
     WHERE push_state = 'pending' AND stopped_at IS NULL AND notify = 1 AND notify_at <= ? AND ends_at > ?
     RETURNING *`,
  )
    .bind(new Date(at).toISOString(), new Date(at).toISOString())
    .all<MessageRow>();
  for (const row of due.results) {
    let state = 'sent';
    let error = '';
    try {
      error = await deliver(env, row, at);
    } catch (e) {
      state = 'failed';
      error = why(e);
    }
    await env.DB.prepare('UPDATE messages SET push_state = ?, push_at = ?, push_error = ? WHERE id = ?')
      .bind(state, new Date(at).toISOString(), error, row.id)
      .run();
    await history(env, row.updated_by, state === 'sent' ? 'msg_push' : 'msg_push_failed', null, row.title_ar);
  }
}

/** To the phones of the test only (the "dev" app). Nothing is kept and it counts for nothing. */
export async function testMessage(env: Env, request: Request, admin: Admin, at = Date.now()) {
  const input = await readJson(request);
  const d = parseMessage({ ...input, startsAt: '' }, at);
  await checkDraft(env, d, input);
  const a = account(env);
  if (!a) throw new HttpError(409, 'push_not_set_up');
  // The dev app never listens to the topics of real users, not even "android".
  const topic = d.platform === 'all' ? 'test' : `test-${d.platform}`;
  try {
    await send(a, {
      condition: `'${topic}' in topics`,
      title: d.titleAr,
      body: d.bodyAr,
      id: 'test',
      action: actionText(d.actionType, d.actionValue),
      until: at + 3600_000,
    }, at);
  } catch (e) {
    throw new HttpError(502, 'push_failed', { reason: e instanceof PushError ? e.message : 'network' });
  }
  await history(env, admin.username, 'msg_test', null, d.titleAr);
  return json({ accepted: true });
}

// Switches, the Hijri correction and the newest versions.

export interface Switch {
  on: boolean;
  reasonAr: string;
  reasonEn: string;
}
export interface Correction {
  country: string;
  year: number;
  month: number;
  days: number;
}
export interface Config {
  switches: Partial<Record<(typeof FEATURES)[number], Switch>>;
  hijri: Correction[];
  latest: { android: string; ios: string };
  /** RELEASED and every version ever named as the newest: "lower than X" is sent to these. */
  versions: { android: string[]; ios: string[] };
}

export function parseSwitches(input: unknown): Config['switches'] {
  if (typeof input !== 'object' || input === null || Array.isArray(input)) throw invalid('switches');
  const out: Config['switches'] = {};
  for (const [key, value] of Object.entries(input as Record<string, Record<string, unknown>>)) {
    const feature = oneOf(FEATURES, key, 'switches');
    if (typeof value?.on !== 'boolean') throw invalid('switches');
    const reasonAr = words(value.reasonAr, `${feature}.reasonAr`, LIMITS.reason);
    // A feature that is off always says why.
    if (!value.on && !reasonAr) throw invalid(`${feature}.reasonAr`, 'reason_required');
    out[feature] = { on: value.on, reasonAr, reasonEn: words(value.reasonEn, `${feature}.reasonEn`, LIMITS.reason) };
  }
  return out;
}

/** ISO 3166 alpha-3, as the city list of the app has it. */
export function parseHijri(input: unknown): Correction[] {
  if (!Array.isArray(input) || input.length > 60) throw invalid('hijri');
  const seen = new Set<string>();
  return input.map((raw: Record<string, unknown>) => {
    const { country, year, month, days } = raw ?? {};
    if (typeof country !== 'string' || !/^[A-Z]{3}$/.test(country)) throw invalid('country');
    if (!Number.isInteger(year) || (year as number) < 1440 || (year as number) > 1500) throw invalid('year');
    if (!Number.isInteger(month) || (month as number) < 1 || (month as number) > 12) throw invalid('month');
    if (!Number.isInteger(days) || Math.abs(days as number) > 2) throw invalid('days');
    const key = `${country} ${year} ${month}`;
    if (seen.has(key)) throw invalid('month', 'twice');
    seen.add(key);
    return { country, year, month, days } as Correction;
  });
}

const merged = (a: string[], b: string[] = []) => [...new Set([...a, ...b])].sort(compareVersions);

export async function config(env: Env): Promise<Config> {
  const { results } = await env.DB.prepare("SELECT k, v FROM meta WHERE k IN ('app_switches', 'app_hijri', 'app_latest', 'app_versions')")
    .all<{ k: string; v: string }>();
  const kept = Object.fromEntries(results.map((r) => [r.k, JSON.parse(r.v)]));
  return {
    switches: kept.app_switches ?? {},
    hijri: kept.app_hijri ?? [],
    latest: { android: '', ios: '', ...kept.app_latest },
    versions: {
      android: merged(RELEASED.android, kept.app_versions?.android),
      ios: merged(RELEASED.ios, kept.app_versions?.ios),
    },
  };
}

export const keep = (env: Env, k: string, v: unknown) =>
  env.DB.prepare('INSERT OR REPLACE INTO meta (k, v) VALUES (?, ?)').bind(k, JSON.stringify(v)).run();

export const getConfig = async (env: Env) => json(await config(env));

export async function setSwitches(env: Env, request: Request, admin: Admin) {
  const next = parseSwitches((await readJson(request)).switches);
  const before = (await config(env)).switches;
  await keep(env, 'app_switches', next);
  for (const feature of FEATURES) {
    const on = next[feature]?.on ?? true;
    if (on !== (before[feature]?.on ?? true)) await history(env, admin.username, on ? 'switch_on' : 'switch_off', null, feature);
  }
  return getConfig(env);
}

export async function setHijri(env: Env, request: Request, admin: Admin) {
  const next = parseHijri((await readJson(request)).hijri);
  await keep(env, 'app_hijri', next);
  await history(env, admin.username, 'hijri_set', null, next.map((c) => `${c.country} ${c.month}/${c.year}: ${c.days}`).join('، ').slice(0, 120));
  return getConfig(env);
}

export async function setLatest(env: Env, request: Request, admin: Admin) {
  const input = await readJson(request);
  const latest = { android: version(input.android, 'android'), ios: version(input.ios, 'ios') };
  const versions = (await config(env)).versions;
  for (const p of ['android', 'ios'] as const) {
    if (latest[p] && !versions[p].includes(latest[p])) {
      versions[p] = [...versions[p], latest[p]].sort(compareVersions).slice(-LIMITS.versions);
    }
  }
  await keep(env, 'app_latest', latest);
  await keep(env, 'app_versions', versions);
  await history(env, admin.username, 'latest_set', null, `Android ${latest.android || '-'} · iPhone ${latest.ios || '-'}`);
  return getConfig(env);
}

// The public document.

/** The same for everybody: nothing in the request changes it. */
export async function appDocument(env: Env, request: Request, at = Date.now()) {
  const time = new Date(at).toISOString();
  const { results } = await env.DB.prepare(
    `SELECT * FROM messages WHERE stopped_at IS NULL AND starts_at <= ?1 AND ends_at > ?1
     ORDER BY starts_at DESC, id LIMIT ${LIMITS.live}`,
  )
    .bind(time)
    .all();
  const { switches, hijri, latest, versions } = await config(env);
  // Which versions a "lower than" reaches by push: any other may notify of it by itself.
  const pushedTo = (r: MessageRow) =>
    (['android', 'ios'] as const).flatMap((p) =>
      r.platform === 'all' || r.platform === p
        ? versions[p].filter((v) => compareVersions(v, r.below_version) < 0).map((v) => `${p}-${v}`)
        : [],
    );
  const ready = account(env) !== null;
  const both = (ar: string, en: string) => ({ ar, ...(en && { en }) });
  return cached(request, {
    schema: 1,
    messages: (results as unknown as MessageRow[]).map((r) => ({
      id: r.id,
      kind: r.kind,
      title: both(r.title_ar, r.title_en),
      body: both(r.body_ar, r.body_en),
      platform: r.platform,
      ...(r.min_version && { minVersion: r.min_version }),
      ...(r.max_version && { maxVersion: r.max_version }),
      ...(r.below_version && { belowVersion: r.below_version }),
      startsAt: r.starts_at,
      endsAt: r.ends_at,
      notify: r.notify === 1,
      // Sent by push, so that a phone that gets pushes does not notify a second time.
      push: ready && ['pending', 'sending', 'sent'].includes(r.push_state),
      ...(r.below_version && { pushTo: pushedTo(r) }),
      ...(r.action_type && { action: { type: r.action_type, ...(r.action_value && { value: r.action_value }) } }),
      ...(r.religious === 1 && { source: r.source }),
    })),
    switches: Object.fromEntries(
      Object.entries(switches).map(([k, s]) => [k, { on: s.on, ...(!s.on && { reason: both(s.reasonAr, s.reasonEn) }) }]),
    ),
    hijri,
    latest: { ...(latest.android && { android: latest.android }), ...(latest.ios && { ios: latest.ios }) },
  });
}

// Backup.

export async function exportApp(env: Env) {
  const { results } = await env.DB.prepare('SELECT * FROM messages ORDER BY created_at, id').all();
  return { ...(await config(env)), messages: (results as unknown as MessageRow[]).map(adminMessage) };
}

/**
 * Messages come back stopped, so that a restore never puts one before people again, let alone
 * notifies them. Settings that were already set stay unless [overwrite].
 */
export async function importApp(env: Env, admin: Admin, input: unknown, overwrite: boolean) {
  const data = (input ?? {}) as Record<string, unknown>;
  const result = { messages: 0, skipped: 0 };
  const current = await env.DB.prepare("SELECT k FROM meta WHERE k IN ('app_switches', 'app_hijri', 'app_latest')").all<{ k: string }>();
  const has = new Set(current.results.map((r) => r.k));
  const restore = async (k: string, parse: () => unknown) => {
    if (has.has(k) && !overwrite) return;
    try {
      await keep(env, k, parse());
    } catch (e) {
      if (!(e instanceof HttpError)) throw e;
    }
  };
  if (data.switches) await restore('app_switches', () => parseSwitches(data.switches));
  if (data.hijri) await restore('app_hijri', () => parseHijri(data.hijri));
  if (data.latest) {
    const latest = data.latest as Record<string, unknown>;
    await restore('app_latest', () => ({ android: version(latest.android, 'android'), ios: version(latest.ios, 'ios') }));
    const versions = (data.versions ?? {}) as Record<string, unknown>;
    const list = (v: unknown) => (Array.isArray(v) ? v.filter((x) => typeof x === 'string' && VERSION.test(x)).slice(-LIMITS.versions) : []);
    const kept = (await config(env)).versions;
    await keep(env, 'app_versions', {
      android: [...new Set([...kept.android, ...list(versions.android)])].sort(compareVersions),
      ios: [...new Set([...kept.ios, ...list(versions.ios)])].sort(compareVersions),
    });
  }
  const messages = Array.isArray(data.messages) ? data.messages.slice(0, 500) : [];
  for (const raw of messages as Record<string, unknown>[]) {
    try {
      const id = typeof raw.id === 'string' && /^[0-9a-f-]{36}$/.test(raw.id) ? raw.id : '';
      if (!id || (await env.DB.prepare('SELECT 1 AS x FROM messages WHERE id = ?').bind(id).first())) {
        result.skipped++;
        continue;
      }
      // Checked as on the day it started, so that one that has ended is still readable.
      const d = parseMessage(raw, Date.parse(String(raw.startsAt)));
      const time = now();
      await env.DB.prepare(
        `INSERT INTO messages (id, ${NAMES}, stopped_at, stopped_by, created_at, created_by, updated_at, updated_by)
         VALUES (${Array(24).fill('?').join(', ')})`,
      )
        .bind(id, ...columns(d), time, admin.username, String(raw.createdAt ?? time).slice(0, 30),
          String(raw.createdBy ?? admin.username).slice(0, 40), time, admin.username)
        .run();
      result.messages++;
    } catch (e) {
      if (!(e instanceof HttpError)) throw e;
      result.skipped++;
    }
  }
  return result;
}
