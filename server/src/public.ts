import { currentAdmin } from './auth';
import type { Env } from './env';
import { HttpError, json, securityHeaders, sha256 } from './http';
import { mimeOf, type Ext } from './images';
import { mediaStore } from './media_store';
import { MEDIA_NAME, searchable, type Block } from './validate';

export interface Row {
  id: string;
  type: 'image' | 'article';
  category: string | null;
  title: string;
  summary: string;
  source: string;
  source_url: string | null;
  reviewed_by: string;
  religious: number;
  review_hash: string | null;
  image: string | null;
  thumb: string | null;
  body: string;
  state: 'draft' | 'published' | 'hidden';
  pinned: number;
  published_at: string | null;
  order_at: string | null;
  publish_at: string | null;
  created_at: string;
  updated_at: string;
  updated_by: string;
  deleted_at: string | null;
  iw: number | null;
  ih: number | null;
  ib: number | null;
  tw: number | null;
  th: number | null;
  tb: number | null;
  push_id: string | null;
  push_state: 'waiting' | 'sending' | 'sent' | 'failed' | 'off' | null;
  push_text: string | null;
  push_at: string | null;
  push_error: string | null;
  /** How many items share its notification. */
  push_items: number;
}

export const SELECT_ITEMS = `SELECT i.*, m.width AS iw, m.height AS ih, m.bytes AS ib, t.width AS tw, t.height AS th, t.bytes AS tb,
    p.state AS push_state, p.text AS push_text, p.push_at, p.push_error,
    (SELECT COUNT(*) FROM items x WHERE x.push_id = i.push_id) AS push_items
  FROM items i LEFT JOIN media m ON m.name = i.image LEFT JOIN media t ON t.name = i.thumb
  LEFT JOIN item_pushes p ON p.id = i.push_id`;

export function mediaShape(origin: string, name: string | null, width: number | null, height: number | null, bytes: number | null) {
  if (!name || width === null) return null;
  return { url: `${origin}/media/${name}`, width, height, bytes, sha256: name.slice(0, 64) };
}

export function publicItem(row: Row, origin: string, withBody: boolean) {
  return {
    id: row.id,
    type: row.type,
    category: row.category,
    title: row.title,
    summary: row.summary,
    source: row.source,
    sourceUrl: row.source_url,
    reviewedBy: row.reviewed_by,
    image: mediaShape(origin, row.image, row.iw, row.ih, row.ib),
    thumb: mediaShape(origin, row.thumb, row.tw, row.th, row.tb),
    ...(withBody ? { body: JSON.parse(row.body) as Block[] } : {}),
    pinned: row.pinned === 1,
    publishedAt: row.published_at,
    updatedAt: row.updated_at,
    // Sent by push, so that a phone that gets those does not notify of it again.
    ...((row.push_state === 'sending' || row.push_state === 'sent') && {
      announced: { id: row.push_id, text: row.push_text, at: row.push_at, one: row.push_items === 1 },
    }),
  };
}

const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Expose-Headers': 'ETag' };

export function preflight() {
  return new Response(null, {
    status: 204,
    headers: {
      ...securityHeaders,
      ...cors,
      'Access-Control-Allow-Methods': 'GET',
      'Access-Control-Allow-Headers': 'If-None-Match',
      'Access-Control-Max-Age': '86400',
    },
  });
}

function matches(request: Request, etag: string) {
  const header = request.headers.get('If-None-Match');
  return !!header && header.split(',').some((t) => t.trim() === '*' || t.trim().replace(/^W\//, '') === etag);
}

/** Kept by nobody without asking again, so that what the owner changed shows at once; a 304 is cheap. */
export async function cached(request: Request, data: unknown): Promise<Response> {
  const body = JSON.stringify(data);
  const etag = `"${(await sha256(body)).slice(0, 32)}"`;
  const headers = {
    ...securityHeaders,
    ...cors,
    'Cache-Control': 'public, max-age=0, must-revalidate',
    'Content-Type': 'application/json; charset=utf-8',
    ETag: etag,
  };
  return matches(request, etag) ? new Response(null, { status: 304, headers }) : new Response(body, { headers });
}

/** The place in the list: the day of publishing until an admin moves the item. */
const PLACE = 'COALESCE(i.order_at, i.published_at)';

function cursorOf(row: Row): string {
  return btoa(JSON.stringify([row.pinned, row.order_at ?? row.published_at, row.id])).replace(/=+$/, '').replace(/\+/g, '-').replace(/\//g, '_');
}

function parseCursor(cursor: string): [number, string, string] {
  try {
    const [pinned, at, id] = JSON.parse(atob(cursor.replace(/-/g, '+').replace(/_/g, '/')));
    if ((pinned === 0 || pinned === 1) && typeof at === 'string' && typeof id === 'string') return [pinned, at, id];
  } catch {
    // falls through
  }
  throw new HttpError(400, 'bad_cursor');
}

export async function library(env: Env, request: Request, url: URL) {
  const type = url.searchParams.get('type');
  if (type !== null && type !== 'image' && type !== 'article') throw new HttpError(400, 'bad_type');
  const category = url.searchParams.get('category');
  const cursor = url.searchParams.get('cursor');
  const q = searchable((url.searchParams.get('q') ?? '').slice(0, 60).trim());
  const asked = Number(url.searchParams.get('limit') ?? 24);
  const limit = Number.isInteger(asked) ? Math.min(50, Math.max(1, asked)) : 24;

  const where = ["i.state = 'published'", 'i.deleted_at IS NULL'];
  const values: unknown[] = [];
  if (type) {
    where.push('i.type = ?');
    values.push(type);
  }
  // Categories are counted for the same type, whichever category or page is asked for.
  const categories = env.DB.prepare(
    `SELECT c.id, c.name_ar AS nameAr, c.name_en AS nameEn, COUNT(*) AS count
     FROM categories c JOIN items i ON i.category = c.id WHERE ${where.join(' AND ')}
     GROUP BY c.id ORDER BY c.sort, c.id`,
  ).bind(...values);
  if (category !== null) {
    where.push('i.category = ?');
    values.push(category);
  }
  if (q) {
    // instr, not LIKE: nothing to escape. Only titles and summaries are searched.
    where.push('instr(i.search, ?) > 0');
    values.push(q);
  }
  if (cursor !== null) {
    where.push(`(i.pinned, ${PLACE}, i.id) < (?, ?, ?)`);
    values.push(...parseCursor(cursor));
  }
  const items = env.DB.prepare(
    `${SELECT_ITEMS} WHERE ${where.join(' AND ')} ORDER BY i.pinned DESC, ${PLACE} DESC, i.id DESC LIMIT ?`,
  ).bind(...values, limit + 1);
  const [cats, rows] = await env.DB.batch([categories, items]);
  const all = rows.results as unknown as Row[];
  const page = all.slice(0, limit);
  return cached(request, {
    schema: 1,
    categories: cats.results,
    items: page.map((r) => publicItem(r, url.origin, false)),
    next: all.length > limit ? cursorOf(page[page.length - 1]) : null,
  });
}

export async function item(env: Env, request: Request, url: URL, id: string) {
  const row = await env.DB.prepare(`${SELECT_ITEMS} WHERE i.id = ? AND i.state = 'published' AND i.deleted_at IS NULL`)
    .bind(id)
    .first<Row>();
  if (!row) return json({ error: 'not_found' }, 404, cors);
  return cached(request, { schema: 1, item: publicItem(row, url.origin, true) });
}

/** Media of published items are public; anything else is for a signed-in admin only. */
export async function media(env: Env, request: Request, name: string, ctx: ExecutionContext) {
  if (!MEDIA_NAME.test(name)) throw new HttpError(404, 'not_found');
  const published = await env.DB.prepare(
    `SELECT 1 AS x FROM items WHERE image = ?1 AND state = 'published' AND deleted_at IS NULL
     UNION ALL SELECT 1 FROM items WHERE thumb = ?1 AND state = 'published' AND deleted_at IS NULL
     UNION ALL SELECT 1 FROM meta WHERE k = 'reciter_pictures' AND instr(v, ?1) > 0 LIMIT 1`,
  )
    .bind(name)
    .first();
  if (!published) {
    const admin = await currentAdmin(env, request);
    const known = admin && (await env.DB.prepare('SELECT 1 AS x FROM media WHERE name = ?').bind(name).first());
    if (!known) throw new HttpError(404, 'not_found');
  }
  const etag = `"${name.slice(0, 64)}"`;
  const headers: Record<string, string> = {
    ...securityHeaders,
    'Content-Type': mimeOf[name.slice(65) as Ext],
    'Cache-Control': published ? 'public, max-age=31536000, immutable' : 'private, no-store',
    ETag: etag,
    ...(published ? cors : {}),
  };
  if (published && matches(request, etag)) return new Response(null, { status: 304, headers });
  // The database was asked first, so a hidden item stays hidden whatever the cache holds. The cache
  // spares reads of the store; on a workers.dev address Cloudflare ignores it, on a domain it works.
  const key = new Request(new URL(`/media/${name}`, request.url));
  if (published) {
    const hit = await caches.default.match(key);
    if (hit) return new Response(hit.body, { headers });
  }
  const file = await mediaStore(env).get(name);
  if (!file) throw new HttpError(404, 'not_found');
  headers['Content-Length'] = String(file.size);
  const response = new Response(file.body, { headers });
  if (published && request.method === 'GET') ctx.waitUntil(caches.default.put(key, response.clone()));
  return response;
}
