// Anonymous usage counts. Privacy rules: no user or device identifier, no address or user agent
// read, stored or logged, no free text from clients, only daily totals.
import adhkar from './adhkar_texts.json';
import { compareVersions, config, keep } from './app';
import type { Admin, Env } from './env';
import { history } from './history';
import { HttpError, json, readJson, securityHeaders } from './http';
import { cached } from './public';
import { searchable } from './validate';

const texts: Record<string, { text: string; source: string }> = adhkar;

export const COUNT_BYTES = 4 * 1024;
export const MAX_IDS = 50;
export const MAX_PER_ID = 100;
export const POPULAR_DAYS = 14;
export const POPULAR_MIN = 3;
export const POPULAR_SIZE = 20;
// Short enough for a change of the owner to show the same day.
const POPULAR_AGE = 600;
const RANK_AGE = 3600;
// What was shared, and after "@" how: "hadith-1@copy". Older copies of the app send no "@".
const SHARE_ID = /^[A-Za-z0-9:_-]{1,80}(@[a-z]{1,16})?$/;
/** The shared thing without how it was shared, in SQL. */
const THING = "CASE WHEN instr(item, '@') > 0 THEN substr(item, 1, instr(item, '@') - 1) ELSE item END";

const cairo = new Intl.DateTimeFormat('en-US', { timeZone: 'Africa/Cairo', year: 'numeric', month: '2-digit', day: '2-digit' });

/** The day in Cairo, as YYYY-MM-DD. */
export function cairoDay(at = Date.now()): string {
  const parts = Object.fromEntries(cairo.formatToParts(at).map((p) => [p.type, p.value]));
  return `${parts.year}-${parts.month}-${parts.day}`;
}

/** Calendar arithmetic on a day, so that daylight saving time cannot skip or repeat one. */
export function daysBefore(day: string, n: number): string {
  return new Date(Date.parse(`${day}T00:00:00Z`) - n * 86400_000).toISOString().slice(0, 10);
}

// Where a copy of the app came from, as the app says it; nothing finer is taken.
export const SOURCES = ['play', 'apk', 'other', 'appstore', 'testflight', 'unknown'] as const;
const VERSION = /^\d{1,2}\.\d{1,2}\.\d{1,3}$/;
/** Different versions kept apart in one day, besides those released; the rest are "other". */
export const DAY_VERSIONS = 20;

export interface Report {
  install: boolean;
  open: boolean;
  shares: [string, number][];
  /** '' from 1.10.1 and older, which never say it. */
  version: string;
  source: string;
}

/** Exactly the fields of the contract: anything else, a text field included, is refused. */
export function parseReport(input: Record<string, unknown>): Report {
  const bad = () => new HttpError(400, 'invalid');
  const { schema, install, open, shares, version = '', source = '', ...rest } = input;
  if (schema !== 1 || typeof install !== 'boolean' || typeof open !== 'boolean' || Object.keys(rest).length) throw bad();
  if (typeof shares !== 'object' || shares === null || Array.isArray(shares)) throw bad();
  if (version !== '' && (typeof version !== 'string' || !VERSION.test(version))) throw bad();
  if (source !== '' && !SOURCES.includes(source as never)) throw bad();
  const entries = Object.entries(shares);
  if (entries.length > MAX_IDS) throw bad();
  for (const [id, n] of entries) {
    if (!SHARE_ID.test(id) || !Number.isInteger(n) || (n as number) < 1 || (n as number) > MAX_PER_ID) throw bad();
  }
  return { install, open, shares: entries as [string, number][], version: version as string, source: source as string };
}

/** Needs no session. It reads the body and its type and length, no other part of the request. */
export async function count(env: Env, request: Request, at = Date.now()) {
  let report: Report;
  try {
    report = parseReport(await readJson(request, COUNT_BYTES));
  } catch (e) {
    throw e instanceof HttpError ? new HttpError(400, 'invalid') : e;
  }
  const day = cairoDay(at);
  const add = env.DB.prepare(
    `INSERT INTO counts (day, kind, item, count) VALUES (?, ?, ?, ?)
     ON CONFLICT (day, kind, item) DO UPDATE SET count = count + excluded.count`,
  );
  const rows = [
    ...(report.install ? [add.bind(day, 'install', '', 1)] : []),
    ...(report.open ? [add.bind(day, 'open', '', 1)] : []),
    ...report.shares.map(([id, n]) => add.bind(day, 'share', id, n)),
  ];
  const kinds = [...(report.install ? ['install'] : []), ...(report.open ? ['open'] : [])];
  if (kinds.length) {
    const { versions } = await config(env);
    const released = JSON.stringify([...versions.android, ...versions.ios]);
    // One statement, so that many at once cannot pass the limit of versions.
    const phone = env.DB.prepare(
      `INSERT INTO phones (day, kind, version, source, count)
       SELECT ?1, ?2, CASE
         WHEN ?3 = '' OR ?3 IN (SELECT value FROM json_each(?5))
           OR EXISTS (SELECT 1 FROM phones WHERE day = ?1 AND version = ?3)
           OR (SELECT COUNT(DISTINCT version) FROM phones WHERE day = ?1 AND version NOT IN ('', 'other')
               AND version NOT IN (SELECT value FROM json_each(?5))) < ?6
         THEN ?3 ELSE 'other' END, ?4, 1
       WHERE true
       ON CONFLICT (day, kind, version, source) DO UPDATE SET count = count + 1`,
    );
    rows.push(...kinds.map((kind) => phone.bind(day, kind, report.version, report.source, released, DAY_VERSIONS)));
  }
  if (rows.length) await env.DB.batch(rows);
  return new Response(null, { status: 204, headers: { ...securityHeaders, 'Cache-Control': 'no-store' } });
}

/**
 * The totals behind /v1/popular, kept in `meta` for an hour: adding up two weeks of rows on every
 * request would use up the free reads of the database.
 */
async function ranking(env: Env, at: number): Promise<[string, number][]> {
  const day = cairoDay(at);
  const kept = await env.DB.prepare("SELECT v FROM meta WHERE k = 'popular'").first<string>('v');
  if (kept) {
    const saved = JSON.parse(kept) as { day: string; at: number; ranked: [string, number][] };
    if (saved.day === day && at - saved.at < RANK_AGE * 1000) return saved.ranked;
  }
  // More than are shown, so that hidden library items leave no gap.
  const { results } = await env.DB.prepare(
    `SELECT ${THING} AS thing, SUM(count) AS n FROM counts WHERE day >= ? AND day <= ? AND kind = 'share'
     GROUP BY thing HAVING thing <> 'app' AND n >= ? ORDER BY n DESC, thing LIMIT ?`,
  )
    .bind(daysBefore(day, POPULAR_DAYS - 1), day, POPULAR_MIN, POPULAR_SIZE * 3)
    .all<{ thing: string; n: number }>();
  const ranked = results.map((r): [string, number] => [r.thing, r.n]);
  await env.DB.prepare("INSERT OR REPLACE INTO meta (k, v) VALUES ('popular', ?)")
    .bind(JSON.stringify({ day, at, ranked }))
    .run();
  return ranked;
}

const libraryId = (id: string) => (id.startsWith('lib:') ? id.slice(4) : null);

/** The titles of those of [ids] that are published library items. */
async function liveTitles(env: Env, ids: string[]): Promise<Map<string, string>> {
  const wanted = ids.flatMap((id) => libraryId(id) ?? []);
  if (!wanted.length) return new Map();
  const { results } = await env.DB.prepare(
    "SELECT id, title FROM items WHERE state = 'published' AND deleted_at IS NULL AND id IN (SELECT value FROM json_each(?))",
  )
    .bind(JSON.stringify(wanted))
    .all<{ id: string; title: string }>();
  return new Map(results.map((r) => [`lib:${r.id}`, r.title]));
}

// What the owner changed of the list. The words of a dhikr are never edited here.

export const PINS = 10;
export const HIDES = 100;
export const POPULAR_TITLE = 40;

export interface PopularEdit {
  titleAr: string;
  titleEn: string;
  /** In the order the owner gave them. */
  pinned: string[];
  hidden: string[];
}

export async function popularEdit(env: Env): Promise<PopularEdit> {
  const kept = await env.DB.prepare("SELECT v FROM meta WHERE k = 'popular_edit'").first<string>('v');
  return { titleAr: '', titleEn: '', pinned: [], hidden: [], ...(kept ? (JSON.parse(kept) as Partial<PopularEdit>) : {}) };
}

export function parsePopularEdit(input: Record<string, unknown>): PopularEdit {
  const invalid = (field: string) => new HttpError(422, 'invalid', { field });
  const title = (value: unknown, field: string) => {
    const s = typeof value === 'string' ? value.trim() : '';
    if (s.length > POPULAR_TITLE || /[\u0000-\u001f\u007f\ufd3e\ufd3f\ufdfa\ufdfb]/.test(s)) throw invalid(field);
    return s;
  };
  const ids = (value: unknown, field: string, max: number) => {
    if (!Array.isArray(value) || value.length > max) throw invalid(field);
    for (const id of value) {
      // A library item, or a dhikr that the app has.
      if (typeof id !== 'string' || !(/^lib:[0-9a-f-]{36}$/.test(id) || Object.hasOwn(texts, id))) throw invalid(field);
    }
    return [...new Set(value as string[])];
  };
  const pinned = ids(input.pinned, 'pinned', PINS);
  const hidden = ids(input.hidden, 'hidden', HIDES);
  if (pinned.some((id) => hidden.includes(id))) throw invalid('hidden');
  return { titleAr: title(input.titleAr, 'titleAr'), titleEn: title(input.titleEn, 'titleEn'), pinned, hidden };
}

/**
 * `items` is what it always was: what was counted, the most first, so that released apps keep
 * working. What the owner pinned is in `pinned`, which claims nothing about how often it was shared.
 */
export async function popular(env: Env, request: Request, at = Date.now()) {
  const ranked = await ranking(env, at);
  const edit = await popularEdit(env);
  // Asked every time: a hidden item leaves the list at once, whatever was kept.
  const titles = await liveTitles(env, [...ranked.map(([id]) => id), ...edit.pinned]);
  const shown = (id: string) => !edit.hidden.includes(id) && (libraryId(id) === null || titles.has(id));
  const named = (id: string) => ({ id, ...(titles.has(id) && { title: titles.get(id) }) });
  const items = ranked
    .filter(([id]) => shown(id))
    .slice(0, POPULAR_SIZE)
    .map(([id, n]) => ({ id, count: n }));
  const pinned = edit.pinned.filter(shown).map(named);
  const title = { ...(edit.titleAr && { ar: edit.titleAr }), ...(edit.titleEn && { en: edit.titleEn }) };
  return cached(
    request,
    { schema: 1, items, ...(pinned.length && { pinned }), ...(Object.keys(title).length && { title }) },
    POPULAR_AGE,
  );
}

// The dashboard.

export async function popularAdmin(env: Env, at = Date.now()) {
  const ranked = await ranking(env, at);
  const edit = await popularEdit(env);
  const titles = await liveTitles(env, [...ranked.map(([id]) => id), ...edit.pinned, ...edit.hidden]);
  const counts = new Map(ranked);
  const entry = (id: string) => ({
    id,
    count: counts.get(id) ?? 0,
    title: titles.get(id) ?? null,
    text: texts[id]?.text ?? null,
    // A library item that is not published is shown to nobody.
    live: libraryId(id) === null || titles.has(id),
  });
  return json({
    titleAr: edit.titleAr,
    titleEn: edit.titleEn,
    days: POPULAR_DAYS,
    minimum: POPULAR_MIN,
    pinned: edit.pinned.map(entry),
    hidden: edit.hidden.map(entry),
    counted: ranked.slice(0, POPULAR_SIZE * 2).map(([id]) => entry(id)),
  });
}

/** What can be pinned: published items of the library, then adhkar of the app. */
export async function popularChoices(env: Env, url: URL) {
  const q = searchable((url.searchParams.get('q') ?? '').slice(0, 60).trim());
  const { results } = await env.DB.prepare(
    `SELECT id, title FROM items WHERE state = 'published' AND deleted_at IS NULL AND (?1 = '' OR instr(search, ?1) > 0)
     ORDER BY published_at DESC LIMIT 15`,
  )
    .bind(q)
    .all<{ id: string; title: string }>();
  const adhkar: { id: string; title: string | null; text: string | null }[] = [];
  if (q) {
    for (const [id, dhikr] of Object.entries(texts)) {
      if (id === q || searchable(dhikr.text).includes(q)) adhkar.push({ id, title: null, text: dhikr.text });
      if (adhkar.length === 15) break;
    }
  }
  return json({ choices: [...results.map((r) => ({ id: `lib:${r.id}`, title: r.title, text: null })), ...adhkar] });
}

export async function setPopular(env: Env, request: Request, admin: Admin) {
  const edit = parsePopularEdit(await readJson(request));
  await keep(env, 'popular_edit', edit);
  await history(env, admin.username, 'popular_set', null, `${edit.pinned.length} + ${edit.hidden.length}`);
  return popularAdmin(env);
}

interface Phone {
  day: string;
  kind: 'install' | 'open';
  version: string;
  source: string;
  count: number;
}

const INSTALL_DAYS = 14;

/**
 * Which versions opened the app, and where the copies came from. Counted since version 2 of the
 * server only, so the average is over the days that have such numbers, seven at most.
 */
async function phones(env: Env, today: string) {
  const since = await env.DB.prepare('SELECT MIN(day) AS d FROM phones').first<string>('d');
  const { results } = await env.DB.prepare('SELECT day, kind, version, source, count FROM phones WHERE day >= ? AND day <= ?')
    .bind(daysBefore(today, INSTALL_DAYS - 1), today)
    .all<Phone>();
  const week = daysBefore(today, 6);
  const days = !since ? 0 : since <= week ? 7 : Math.round((Date.parse(today) - Date.parse(since)) / 86400_000) + 1;
  const opens = results.filter((r) => r.kind === 'open' && r.day >= week);
  const all = opens.reduce((sum, r) => sum + r.count, 0);
  const one = (n: number) => (days ? Math.round((n / days) * 10) / 10 : 0);
  const by = (rows: Phone[], key: 'version' | 'source') => {
    const sums = new Map<string, { today: number; week: number }>();
    for (const r of rows) {
      const sum = sums.get(r[key]) ?? { today: 0, week: 0 };
      sum.week += r.count;
      if (r.day === today) sum.today += r.count;
      sums.set(r[key], sum);
    }
    return [...sums]
      .sort((a, b) => b[1].week - a[1].week || a[0].localeCompare(b[0]))
      .map(([id, s]) => ({ id, today: s.today, average7: one(s.week), share: all ? Math.round((s.week / all) * 100) : 0 }));
  };
  const { versions } = await config(env);
  const newest = [...versions.android, ...versions.ios].sort(compareVersions).at(-1)!;
  // A phone that does not say its version is 1.10.1 or older.
  const old = opens.filter((r) => r.version === '' || (r.version !== 'other' && compareVersions(r.version, newest) < 0));
  const installs = [...new Set(results.filter((r) => r.kind === 'install').map((r) => r.day))].sort().reverse().map((day) => {
    const rows = results.filter((r) => r.kind === 'install' && r.day === day);
    const split = (key: 'version' | 'source') => {
      const sums = new Map<string, number>();
      for (const r of rows) sums.set(r[key], (sums.get(r[key]) ?? 0) + r.count);
      return [...sums].sort((a, b) => b[1] - a[1]).map(([id, count]) => ({ id, count }));
    };
    return { day, total: rows.reduce((sum, r) => sum + r.count, 0), versions: split('version'), sources: split('source') };
  });
  return {
    since,
    newest,
    versions: by(opens, 'version'),
    sources: by(opens, 'source'),
    installs,
    old: {
      today: old.filter((r) => r.day === today).reduce((sum, r) => sum + r.count, 0),
      average7: one(old.reduce((sum, r) => sum + r.count, 0)),
    },
  };
}

/** For the dashboard. "7 days" and "30 days" include today. */
export async function stats(env: Env, at = Date.now()) {
  const today = cairoDay(at);
  const week = daysBefore(today, 6);
  const month = daysBefore(today, 29);
  const [totals, opens, top] = await env.DB.batch([
    env.DB.prepare(
      `SELECT kind, SUM(count) AS total,
         SUM(CASE WHEN day = ?1 THEN count ELSE 0 END) AS today,
         SUM(CASE WHEN day >= ?2 THEN count ELSE 0 END) AS week
       FROM counts GROUP BY kind`,
    ).bind(today, week),
    env.DB.prepare("SELECT day, count FROM counts WHERE day >= ? AND kind = 'open'").bind(month),
    env.DB.prepare(
      `SELECT s.thing AS id, s.n AS count, i.title FROM
         (SELECT ${THING} AS thing, SUM(count) AS n FROM counts WHERE kind = 'share' GROUP BY thing ORDER BY n DESC, thing LIMIT 20) s
       LEFT JOIN items i ON s.thing = 'lib:' || i.id ORDER BY s.n DESC, s.thing`,
    ),
  ]);
  const shown = (top.results as { id: string; count: number; title: string | null }[]);
  const ways = await env.DB.prepare(
    `SELECT ${THING} AS thing, substr(item, instr(item, '@') + 1) AS how, SUM(count) AS n FROM counts
     WHERE kind = 'share' AND instr(item, '@') > 0 AND ${THING} IN (SELECT value FROM json_each(?))
     GROUP BY thing, how ORDER BY n DESC, how`,
  )
    .bind(JSON.stringify(shown.map((r) => r.id)))
    .all<{ thing: string; how: string; n: number }>();
  const of = (kind: string) => {
    const row = (totals.results as { kind: string; total: number; today: number; week: number }[]).find((r) => r.kind === kind);
    return { today: row?.today ?? 0, week: row?.week ?? 0, total: row?.total ?? 0 };
  };
  const opened = new Map((opens.results as { day: string; count: number }[]).map((r) => [r.day, r.count]));
  const days = Array.from({ length: 30 }, (_, i) => {
    const day = daysBefore(today, 29 - i);
    return { day, active: opened.get(day) ?? 0 };
  });
  return json({
    today,
    installs: of('install'),
    active: { today: of('open').today, average7: Math.round((of('open').week / 7) * 10) / 10 },
    days,
    shares: of('share'),
    phones: await phones(env, today),
    top: shown.map((r) => ({
      id: r.id,
      count: r.count,
      title: r.title || null,
      text: texts[r.id]?.text ?? null,
      source: texts[r.id]?.source ?? null,
      how: ways.results.filter((w) => w.thing === r.id).map((w) => ({ how: w.how, count: w.n })),
    })),
  });
}
