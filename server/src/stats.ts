// Anonymous usage counts. Privacy rules: no user or device identifier, no address or user agent
// read, stored or logged, no free text from clients, only daily totals.
import adhkar from './adhkar_texts.json';
import type { Env } from './env';
import { HttpError, json, readJson, securityHeaders } from './http';
import { cached } from './public';

const texts: Record<string, { text: string; source: string }> = adhkar;

export const COUNT_BYTES = 4 * 1024;
export const MAX_IDS = 50;
export const MAX_PER_ID = 100;
export const POPULAR_DAYS = 14;
export const POPULAR_MIN = 3;
export const POPULAR_SIZE = 20;
const POPULAR_AGE = 3600;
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

export interface Report {
  install: boolean;
  open: boolean;
  shares: [string, number][];
}

/** Exactly the fields of the contract: anything else, a text field included, is refused. */
export function parseReport(input: Record<string, unknown>): Report {
  const bad = () => new HttpError(400, 'invalid');
  const { schema, install, open, shares, ...rest } = input;
  if (schema !== 1 || typeof install !== 'boolean' || typeof open !== 'boolean' || Object.keys(rest).length) throw bad();
  if (typeof shares !== 'object' || shares === null || Array.isArray(shares)) throw bad();
  const entries = Object.entries(shares);
  if (entries.length > MAX_IDS) throw bad();
  for (const [id, n] of entries) {
    if (!SHARE_ID.test(id) || !Number.isInteger(n) || (n as number) < 1 || (n as number) > MAX_PER_ID) throw bad();
  }
  return { install, open, shares: entries as [string, number][] };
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
    if (saved.day === day && at - saved.at < POPULAR_AGE * 1000) return saved.ranked;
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

export async function popular(env: Env, request: Request, at = Date.now()) {
  const ranked = await ranking(env, at);
  const wanted = ranked.flatMap(([id]) => libraryId(id) ?? []);
  // Asked every time: a hidden item leaves the list at once, whatever was kept.
  const live = new Set<string>();
  if (wanted.length) {
    const { results } = await env.DB.prepare(
      "SELECT id FROM items WHERE state = 'published' AND deleted_at IS NULL AND id IN (SELECT value FROM json_each(?))",
    )
      .bind(JSON.stringify(wanted))
      .all<{ id: string }>();
    for (const row of results) live.add(row.id);
  }
  const items = ranked
    .filter(([id]) => libraryId(id) === null || live.has(libraryId(id)!))
    .slice(0, POPULAR_SIZE)
    .map(([id, n]) => ({ id, count: n }));
  return cached(request, { schema: 1, items }, POPULAR_AGE);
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
