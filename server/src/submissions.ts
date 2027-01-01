/**
 * What people send from the app: words or one picture for the library, and reports of an item.
 * Nothing is published by itself. There is no account and no identifier; the network address is
 * only counted, as a keyed hash, to keep floods out, and is never kept beside what was sent.
 */
import * as admins from './admin';
import { announce, announceDue, parseNotify } from './announce';
import { config } from './app';
import { tag } from './auth';
import type { Admin, Env } from './env';
import { dropUnused, hashOf, storeImage } from './files';
import { history } from './history';
import { HttpError, json, now, readBytes, readJson, securityHeaders } from './http';
import { inspectImage } from './images';

export const SEND_LIMITS = {
  title: 80,
  text: 3000,
  caption: 500,
  source: 500,
  name: 40,
  note: 300,
  imageBytes: 1_500_000,
  jsonBytes: 32 * 1024,
  /** Per address. */
  perQuarter: 3,
  perDay: 10,
  /** From everybody in one day: the free plan allows 1,000 file writes. */
  allPerDay: 200,
  /** Waiting for a decision. */
  waiting: 300,
  waitingImageBytes: 40_000_000,
};

export const TYPES = ['hadith', 'dua', 'saying'] as const;
export const REPORT_REASONS = ['wrong_text', 'wrong_source', 'offensive', 'rights', 'other'] as const;
export const REJECT_REASONS = ['source', 'not_fit', 'duplicate', 'offensive', 'picture', 'rights'] as const;

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const DAY = 86400_000;
const QUARTER = 15 * 60_000;
/** A decision is remembered this long, so that the sender can still see it. */
const KEPT_DAYS = 90;

const invalid = (field: string, code = 'invalid') => new HttpError(422, code, { field });

/** Kept as typed but for the line ends: nothing here may correct what was written. */
function words(value: unknown, field: string, max: number, required = false, lines = false): string {
  if (value === undefined || value === null) value = '';
  if (typeof value !== 'string') throw invalid(field);
  const s = value.replace(/\r\n?/g, '\n').trim();
  if (/[\u0000-\u0009\u000b-\u001f\u007f]/.test(s) || (!lines && s.includes('\n'))) throw invalid(field);
  if (s.length > max) throw invalid(field, 'too_long');
  if (required && !s) throw invalid(field, 'required');
  return s;
}

export interface Sent {
  kind: 'text' | 'image' | 'report';
  type: string;
  title: string;
  body: string;
  source: string;
  name: string;
  itemId: string | null;
  reason: string;
}

const FIELDS = {
  text: ['schema', 'kind', 'type', 'title', 'text', 'source', 'name', 'agree', 'website'],
  image: ['schema', 'kind', 'title', 'text', 'source', 'name', 'agree', 'website'],
  report: ['schema', 'kind', 'itemId', 'reason', 'note', 'website'],
};

/** Exactly the fields of the contract; `website` is the honeypot and is judged by the caller. */
export function parseSent(input: Record<string, unknown>): Sent {
  const kind = input.kind;
  if (input.schema !== 1 || (kind !== 'text' && kind !== 'image' && kind !== 'report')) throw invalid('kind');
  const extra = Object.keys(input).find((k) => !FIELDS[kind].includes(k));
  if (extra) throw invalid(extra);
  if (kind === 'report') {
    if (typeof input.itemId !== 'string' || !UUID.test(input.itemId)) throw invalid('itemId');
    if (!REPORT_REASONS.includes(input.reason as never)) throw invalid('reason');
    return {
      kind, type: '', title: '', source: '', name: '', itemId: input.itemId, reason: input.reason as string,
      body: words(input.note, 'note', SEND_LIMITS.note, false, true),
    };
  }
  if (input.agree !== true) throw invalid('agree', 'required');
  if (kind === 'text' && !TYPES.includes(input.type as never)) throw invalid('type');
  return {
    kind,
    type: kind === 'text' ? (input.type as string) : '',
    title: words(input.title, 'title', SEND_LIMITS.title, true),
    body: words(input.text, 'text', kind === 'text' ? SEND_LIMITS.text : SEND_LIMITS.caption, kind === 'text', true),
    source: words(input.source, 'source', SEND_LIMITS.source, true, true),
    name: words(input.name, 'name', SEND_LIMITS.name),
    itemId: null,
    reason: '',
  };
}

/** An IPv6 user holds a whole /64, so the /64 is what is counted. */
export function addressGroup(ip: string): string {
  if (!ip.includes(':')) return ip;
  const [head, tail = ''] = ip.toLowerCase().split('::');
  const front = head ? head.split(':') : [];
  const back = tail ? tail.split(':') : [];
  const all = [...front, ...Array(Math.max(0, 8 - front.length - back.length)).fill('0'), ...back];
  return all.slice(0, 4).map((g) => g.replace(/^0+(?=.)/, '')).join(':');
}

/** Counts this try first and only then decides, so that parallel tries cannot slip through. */
async function limit(env: Env, request: Request, at: number) {
  const key = await tag(env, `send:${addressGroup(request.headers.get('CF-Connecting-IP') ?? 'local')}`);
  await env.DB.batch([
    env.DB.prepare('DELETE FROM submit_attempts WHERE at < ?').bind(at - DAY),
    env.DB.prepare('INSERT INTO submit_attempts VALUES (?, ?)').bind(key, at),
  ]);
  const row = await env.DB.prepare(
    `SELECT COUNT(*) AS day, SUM(at > ?) AS quarter FROM submit_attempts WHERE key = ?`,
  )
    .bind(at - QUARTER, key)
    .first<{ day: number; quarter: number }>();
  if (row!.quarter > SEND_LIMITS.perQuarter) throw new HttpError(429, 'too_many', { retryAfter: QUARTER / 1000 });
  if (row!.day > SEND_LIMITS.perDay) throw new HttpError(429, 'too_many', { retryAfter: DAY / 1000 });
}

/** The queue and its pictures stay small, whoever sends. */
async function room(env: Env, at: number, imageBytes: number) {
  const row = await env.DB.prepare(
    `SELECT (SELECT COUNT(*) FROM submissions WHERE state = 'pending') AS waiting,
       (SELECT COUNT(*) FROM submissions WHERE created_at > ?) AS today,
       (SELECT COALESCE(SUM(m.bytes), 0) FROM media m WHERE EXISTS
         (SELECT 1 FROM submissions s WHERE s.image = m.name AND s.state = 'pending')) AS bytes`,
  )
    .bind(new Date(at - DAY).toISOString())
    .first<{ waiting: number; today: number; bytes: number }>();
  if (row!.today >= SEND_LIMITS.allPerDay || row!.waiting >= SEND_LIMITS.waiting ||
      (imageBytes && row!.bytes + imageBytes > SEND_LIMITS.waitingImageBytes)) {
    throw new HttpError(503, 'queue_full');
  }
}

/** The words of a request: JSON, or a form with the words in "fields" and one file in "picture". */
async function readSent(request: Request): Promise<{ input: Record<string, unknown>; picture: Uint8Array<ArrayBuffer> | null }> {
  const type = request.headers.get('Content-Type') ?? '';
  if (!type.startsWith('multipart/form-data')) {
    return { input: await readJson(request, SEND_LIMITS.jsonBytes), picture: null };
  }
  const bytes = await readBytes(request, SEND_LIMITS.imageBytes + SEND_LIMITS.jsonBytes);
  let form: FormData;
  let input: unknown;
  try {
    form = await new Response(bytes, { headers: { 'Content-Type': type } }).formData();
    input = JSON.parse(String(form.get('fields') ?? ''));
  } catch {
    throw new HttpError(400, 'bad_json');
  }
  if (typeof input !== 'object' || input === null || Array.isArray(input)) throw new HttpError(400, 'bad_json');
  const parts = [...form.keys()];
  const file = form.get('picture') as unknown as Blob | string | null;
  if (parts.length !== 2 || file === null || typeof file === 'string') throw invalid('picture');
  if (file.size > SEND_LIMITS.imageBytes) throw new HttpError(413, 'too_large');
  return { input: input as Record<string, unknown>, picture: new Uint8Array(await file.arrayBuffer()) };
}

const answer = (id: string) => json({ schema: 1, id, state: 'pending' }, 201);

/**
 * POST /v1/submissions. No session. The app is no web page: a browser would send an Origin, and the
 * header below cannot be sent from another site without a preflight that is refused.
 */
export async function submit(env: Env, request: Request, at = Date.now()) {
  if (request.headers.get('X-Adhkari') !== '1' || request.headers.get('Origin') !== null) {
    throw new HttpError(403, 'not_allowed');
  }
  const { input, picture } = await readSent(request);
  // A field no person sees: whoever fills it is a program, and is told that all went well.
  if (input.website !== undefined && input.website !== '') return answer(crypto.randomUUID());
  const sent = parseSent(input);
  if ((sent.kind === 'image') !== (picture !== null)) throw invalid('picture');
  // Reports stay open: people must be able to report what is already published.
  if (sent.kind !== 'report' && (await config(env)).switches.submissions?.on === false) {
    throw new HttpError(503, 'off');
  }
  const info = picture ? inspectImage(picture) : null;
  await limit(env, request, at);
  await room(env, at, picture?.length ?? 0);
  if (sent.itemId) {
    const live = await env.DB.prepare("SELECT 1 AS x FROM items WHERE id = ? AND state = 'published' AND deleted_at IS NULL")
      .bind(sent.itemId)
      .first();
    if (!live) throw new HttpError(404, 'not_found');
  }
  const image = picture ? await storeImage(env, picture, info!, await hashOf(env, picture)) : null;
  const id = crypto.randomUUID();
  await env.DB.prepare(
    `INSERT INTO submissions (id, kind, type, title, body, source, name, image, item_id, reason, created_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  )
    .bind(id, sent.kind, sent.type, sent.title, sent.body, sent.source, sent.name, image, sent.itemId, sent.reason,
      new Date(at).toISOString())
    .run();
  return answer(id);
}

/** GET /v1/submissions?ids=a,b: what became of what this phone sent. Only who sent knows the ids. */
export async function states(env: Env, url: URL) {
  const ids = (url.searchParams.get('ids') ?? '').split(',').filter((id) => UUID.test(id)).slice(0, 30);
  const { results } = await env.DB.prepare(
    `SELECT s.id, s.state, s.reason, i.id AS item FROM submissions s
     LEFT JOIN items i ON i.id = s.item_id AND i.state = 'published' AND i.deleted_at IS NULL
     WHERE s.kind != 'report' AND s.id IN (SELECT value FROM json_each(?))`,
  )
    .bind(JSON.stringify(ids))
    .all<{ id: string; state: string; reason: string; item: string | null }>();
  return json(
    {
      schema: 1,
      items: results.map((r) => ({
        id: r.id,
        state: r.state,
        ...(r.state === 'rejected' && { reason: r.reason }),
        ...(r.state === 'approved' && r.item && { itemId: r.item }),
      })),
    },
    200,
    { ...securityHeaders },
  );
}

// The dashboard.

interface Row {
  id: string;
  kind: Sent['kind'];
  type: string;
  title: string;
  body: string;
  source: string;
  name: string;
  image: string | null;
  item_id: string | null;
  reason: string;
  state: string;
  created_at: string;
  decided_at: string | null;
  decided_by: string;
  item_title: string | null;
  width: number | null;
  height: number | null;
  bytes: number | null;
}

const SELECT = `SELECT s.*, i.title AS item_title, m.width, m.height, m.bytes FROM submissions s
  LEFT JOIN items i ON i.id = s.item_id LEFT JOIN media m ON m.name = s.image`;

const view = (r: Row, origin: string) => ({
  id: r.id,
  kind: r.kind,
  type: r.type,
  title: r.title,
  text: r.body,
  source: r.source,
  name: r.name,
  image: r.image ? { url: `${origin}/media/${r.image}`, width: r.width, height: r.height, bytes: r.bytes } : null,
  itemId: r.item_id,
  itemTitle: r.item_title,
  reason: r.reason,
  state: r.state,
  createdAt: r.created_at,
  decidedAt: r.decided_at,
  decidedBy: r.decided_by,
});

export async function waiting(env: Env): Promise<number> {
  return (await env.DB.prepare("SELECT COUNT(*) AS n FROM submissions WHERE state = 'pending'").first<number>('n'))!;
}

export async function list(env: Env, url: URL) {
  const decided = url.searchParams.get('state') === 'decided';
  const { results } = await env.DB.prepare(
    `${SELECT} WHERE s.state ${decided ? "!=" : '='} 'pending' ORDER BY ${decided ? 's.decided_at DESC' : 's.created_at'}, s.id LIMIT 100`,
  ).all();
  return json({
    waiting: await waiting(env),
    submissions: (results as unknown as Row[]).map((r) => view(r, url.origin)),
  });
}

async function pending(env: Env, id: string): Promise<Row> {
  const row = await env.DB.prepare(`${SELECT} WHERE s.id = ?`).bind(id).first<Row>();
  if (!row) throw new HttpError(404, 'not_found');
  if (row.state !== 'pending') throw new HttpError(409, 'already_decided');
  return row;
}

/** What was sent goes with the decision; only the id, the state and the reason stay. */
const decide = (env: Env, id: string, state: 'approved' | 'rejected', by: string, reason: string, item: string | null) =>
  env.DB.prepare(
    `UPDATE submissions SET state = ?, reason = ?, item_id = ?, title = '', body = '', source = '', name = '', image = NULL,
       decided_at = ?, decided_by = ? WHERE id = ? AND state = 'pending'`,
  ).bind(state, reason, item, now(), by, id);

/** Claimed first, so that two admins never make two items of one submission. */
async function claim(env: Env, id: string, state: 'approved' | 'rejected', by: string, reason: string, item: string | null) {
  const done = await decide(env, id, state, by, reason, item).run();
  if (!done.meta.changes) throw new HttpError(409, 'already_decided');
}

/**
 * The admin's own version of what was sent becomes a published item, with the admin as its author
 * and under the same rules as any other: a religious text needs its source and reviewer.
 */
export async function approve(env: Env, request: Request, admin: Admin, id: string) {
  const row = await pending(env, id);
  if (row.kind === 'report') throw new HttpError(409, 'is_report');
  const input = await readJson(request, 200_000);
  const type = row.kind === 'image' ? 'image' : 'article';
  const item = crypto.randomUUID();
  const notify = parseNotify(input.notify, admin);
  const publish = await admins.preparePublished(env, admin, item, type, input);
  // The item first: had it failed after the decision, what was sent would be gone.
  await publish();
  const taken = await decide(env, id, 'approved', admin.username, '', item).run();
  if (!taken.meta.changes) {
    await env.DB.prepare('DELETE FROM items WHERE id = ?').bind(item).run();
    throw new HttpError(409, 'already_decided');
  }
  await dropUnused(env, [row.image]);
  await history(env, admin.username, 'sub_approve', item, String(input.title ?? ''));
  if (notify) {
    await announce(env, [item], notify, admin.username);
    await announceDue(env);
  }
  return json({ itemId: item }, 201);
}

export async function reject(env: Env, request: Request, admin: Admin, id: string) {
  const { reason } = await readJson(request);
  const row = await pending(env, id);
  if (row.kind !== 'report' && !REJECT_REASONS.includes(reason as never)) throw new HttpError(422, 'invalid', { field: 'reason' });
  await claim(env, id, 'rejected', admin.username, row.kind === 'report' ? row.reason : (reason as string), row.kind === 'report' ? row.item_id : null);
  await dropUnused(env, [row.image]);
  await history(env, admin.username, row.kind === 'report' ? 'report_dismiss' : 'sub_reject', row.item_id, row.title || row.item_title || '');
  return json({ ok: true });
}

/** A report that was acted on; with [hide] the item leaves the library at once. */
export async function resolve(env: Env, request: Request, admin: Admin, id: string) {
  const { hide } = await readJson(request);
  const row = await pending(env, id);
  if (row.kind !== 'report') throw new HttpError(409, 'not_a_report');
  await claim(env, id, 'approved', admin.username, row.reason, row.item_id);
  if (hide === true) {
    await env.DB.prepare("UPDATE items SET state = 'hidden', publish_at = NULL, updated_at = ?, updated_by = ? WHERE id = ? AND state = 'published'")
      .bind(now(), admin.username, row.item_id)
      .run();
  }
  await history(env, admin.username, hide === true ? 'report_hide' : 'report_done', row.item_id, row.item_title ?? '');
  return json({ ok: true });
}

/** Once a day: decisions that are old. */
export async function forget(env: Env, at: number) {
  await env.DB.batch([
    env.DB.prepare("DELETE FROM submissions WHERE state != 'pending' AND decided_at < ?").bind(new Date(at - KEPT_DAYS * DAY).toISOString()),
    env.DB.prepare('DELETE FROM submit_attempts WHERE at < ?').bind(at - DAY),
  ]);
}
