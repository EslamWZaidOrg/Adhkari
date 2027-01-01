import { announce, announceDue, parseNotify, withdraw } from './announce';
import type { Admin, Env } from './env';
import { history } from './history';
import { dropUnused, hashOf, maxStorage, removeMedia, storeImage, USED } from './files';
import { HttpError, json, now, randomHex, readBytes, readJson } from './http';
import { inspectImage, MAX_IMAGE_BYTES, mimeOf } from './images';
import { mediaShape, SELECT_ITEMS, type Row } from './public';
import { forget, waiting } from './submissions';
import { contentHash, missingToPublish, parseContent, searchable, type Block, type Content } from './validate';

export const TRASH_DAYS = 30;
/** How far ahead a draft may be planned. */
export const SCHEDULE_DAYS = 90;
export const BULK = 50;
export { HASH_HERE_BYTES } from './files';
const ITEM_BYTES = 2_500_000;

function contentOf(row: Row): Content {
  return {
    category: row.category,
    title: row.title,
    summary: row.summary,
    source: row.source,
    sourceUrl: row.source_url,
    reviewedBy: row.reviewed_by,
    religious: row.religious === 1,
    image: row.image,
    thumb: row.thumb,
    body: JSON.parse(row.body) as Block[],
  };
}

const reviewed = async (row: Row) => row.review_hash !== null && row.review_hash === (await contentHash(contentOf(row)));

async function adminItem(row: Row, origin: string, withBody: boolean) {
  const content = contentOf(row);
  return {
    id: row.id,
    type: row.type,
    state: row.state,
    ...content,
    body: withBody ? content.body : undefined,
    reviewConfirmed: withBody ? await reviewed(row) : row.review_hash !== null,
    imageInfo: mediaShape(origin, row.image, row.iw, row.ih, row.ib),
    thumbInfo: mediaShape(origin, row.thumb, row.tw, row.th, row.tb),
    pinned: row.pinned === 1,
    publishedAt: row.published_at,
    publishAt: row.publish_at,
    // The notification that told of it, or waits to.
    push: row.push_id ? { state: row.push_state, text: row.push_text, at: row.push_at, error: row.push_error } : null,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
    updatedBy: row.updated_by,
    deletedAt: row.deleted_at,
  };
}

async function find(env: Env, id: string): Promise<Row> {
  const row = await env.DB.prepare(`${SELECT_ITEMS} WHERE i.id = ?`).bind(id).first<Row>();
  if (!row) throw new HttpError(404, 'not_found');
  return row;
}

async function itemResponse(env: Env, request: Request, id: string, status = 200) {
  return json({ item: await adminItem(await find(env, id), new URL(request.url).origin, true) }, status);
}

/** Someone else saved since this editor loaded the item. */
async function checkFresh(row: Row, request: Request, base: unknown) {
  if (base !== row.updated_at) {
    throw new HttpError(409, 'conflict', { item: await adminItem(row, new URL(request.url).origin, true) });
  }
}

/** Always later than the last one, so that two saves in one millisecond still differ. */
function after(previous: string): string {
  return new Date(Math.max(Date.now(), Date.parse(previous) + 1)).toISOString();
}

async function checkReferences(env: Env, c: Content) {
  if (c.category && !(await env.DB.prepare('SELECT 1 AS x FROM categories WHERE id = ?').bind(c.category).first())) {
    throw new HttpError(422, 'unknown_category', { field: 'category' });
  }
  for (const name of [c.image, c.thumb]) {
    if (!name) continue;
    const media = await env.DB.prepare('SELECT width FROM media WHERE name = ?').bind(name).first<{ width: number }>();
    if (!media) throw new HttpError(422, 'unknown_media', { field: 'image' });
    if (name === c.thumb && media.width > 480) throw new HttpError(422, 'thumb_too_wide', { field: 'thumb' });
  }
}

const searchText = (c: Content) => searchable(`${c.title}\n${c.summary}`);

const insert = (env: Env, admin: Admin, id: string, type: string, c: Content, review: string | null, state: 'draft' | 'published') => {
  const time = now();
  return env.DB.prepare(
    `INSERT INTO items (id, type, category, title, summary, source, source_url, reviewed_by, religious, review_hash,
       image, thumb, body, search, state, published_at, created_at, updated_at, updated_by)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  )
    .bind(
      id, type, c.category, c.title, c.summary, c.source, c.sourceUrl, c.reviewedBy, c.religious ? 1 : 0, review,
      c.image, c.thumb, JSON.stringify(c.body), searchText(c), state, state === 'published' ? time : null, time, time,
      admin.username,
    )
    .run();
};

export async function createItem(env: Env, request: Request, admin: Admin) {
  const input = await readJson(request, ITEM_BYTES);
  if (input.type !== 'image' && input.type !== 'article') throw new HttpError(422, 'invalid', { field: 'type' });
  const c = parseContent(input, input.type);
  await checkReferences(env, c);
  const id = crypto.randomUUID();
  await insert(env, admin, id, input.type, c, input.reviewConfirmed === true ? await contentHash(c) : null, 'draft');
  await history(env, admin.username, 'create', id, c.title);
  return itemResponse(env, request, id, 201);
}

/** Checks [input] as for publishing, and returns what then makes it a published item. */
export async function preparePublished(env: Env, admin: Admin, id: string, type: 'image' | 'article', input: Record<string, unknown>) {
  const c = parseContent(input, type);
  await checkReferences(env, c);
  const reviewTick = input.reviewConfirmed === true;
  const missing = missingToPublish(type, c, reviewTick);
  if (missing.length) throw new HttpError(422, 'cannot_publish', { missing });
  const hash = reviewTick ? await contentHash(c) : null;
  return () => insert(env, admin, id, type, c, hash, 'published');
}

export async function getItem(env: Env, request: Request, id: string) {
  return itemResponse(env, request, id);
}

export async function updateItem(env: Env, request: Request, admin: Admin, id: string) {
  const input = await readJson(request, ITEM_BYTES);
  const row = await find(env, id);
  if (row.deleted_at) throw new HttpError(409, 'in_trash');
  await checkFresh(row, request, input.baseUpdatedAt);
  const c = parseContent(input, row.type);
  await checkReferences(env, c);
  const hash = await contentHash(c);
  let review = input.reviewConfirmed === true ? hash : null;
  if (row.state === 'published') {
    // What is public must stay publishable: an edit of reviewed text needs the tick again.
    if (!review && hash === (await contentHash(contentOf(row)))) review = row.review_hash;
    const missing = missingToPublish(row.type, c, review === hash);
    if (missing.length) throw new HttpError(422, 'cannot_publish', { missing });
  }
  const done = await env.DB.prepare(
    `UPDATE items SET category = ?, title = ?, summary = ?, source = ?, source_url = ?, reviewed_by = ?, religious = ?,
       review_hash = ?, image = ?, thumb = ?, body = ?, search = ?, updated_at = ?, updated_by = ?
     WHERE id = ? AND updated_at = ?`,
  )
    .bind(
      c.category, c.title, c.summary, c.source, c.sourceUrl, c.reviewedBy, c.religious ? 1 : 0, review,
      c.image, c.thumb, JSON.stringify(c.body), searchText(c), after(row.updated_at), admin.username, id, row.updated_at,
    )
    .run();
  if (!done.meta.changes) await checkFresh(await find(env, id), request, null);
  await history(env, admin.username, 'update', id, c.title);
  return itemResponse(env, request, id);
}

export async function setState(env: Env, request: Request, admin: Admin, id: string) {
  const input = await readJson(request);
  const state = input.state;
  if (state !== 'draft' && state !== 'published' && state !== 'hidden') {
    throw new HttpError(422, 'invalid', { field: 'state' });
  }
  const notify = parseNotify(input.notify, admin);
  const row = await find(env, id);
  if (row.deleted_at) throw new HttpError(409, 'in_trash');
  await checkFresh(row, request, input.baseUpdatedAt);
  if (state === 'published') {
    const missing = missingToPublish(row.type, contentOf(row), await reviewed(row));
    if (missing.length) throw new HttpError(422, 'cannot_publish', { missing });
  }
  const time = after(row.updated_at);
  // Only the version that was checked may change state, never one saved in between.
  const done = await env.DB.prepare(
    'UPDATE items SET state = ?, published_at = ?, publish_at = NULL, updated_at = ?, updated_by = ? WHERE id = ? AND updated_at = ?',
  )
    .bind(state, row.published_at ?? (state === 'published' ? time : null), time, admin.username, id, row.updated_at)
    .run();
  if (!done.meta.changes) await checkFresh(await find(env, id), request, null);
  const action = { published: 'publish', hidden: 'hide', draft: 'unpublish' }[state];
  await history(env, admin.username, action, id, row.title);
  // A plan that this replaces takes its notification with it.
  await withdraw(env, [id]);
  if (notify && state === 'published' && row.state !== 'published') {
    await announce(env, [id], notify, admin.username);
    await announceDue(env);
  }
  return itemResponse(env, request, id);
}

export async function setPinned(env: Env, request: Request, admin: Admin, id: string) {
  const input = await readJson(request);
  const row = await find(env, id);
  if (row.deleted_at) throw new HttpError(409, 'in_trash');
  await checkFresh(row, request, input.baseUpdatedAt);
  await env.DB.prepare('UPDATE items SET pinned = ?, updated_at = ?, updated_by = ? WHERE id = ?')
    .bind(input.pinned === true ? 1 : 0, after(row.updated_at), admin.username, id)
    .run();
  await history(env, admin.username, input.pinned === true ? 'pin' : 'unpin', id, row.title);
  return itemResponse(env, request, id);
}

export async function trashItem(env: Env, admin: Admin, id: string, forever: boolean) {
  const row = await find(env, id);
  if (forever) {
    if (!row.deleted_at) throw new HttpError(409, 'not_in_trash');
    await env.DB.prepare('DELETE FROM items WHERE id = ?').bind(id).run();
    await dropUnused(env, [row.image, row.thumb]);
  } else {
    await env.DB.prepare('UPDATE items SET deleted_at = ?, publish_at = NULL, updated_at = ?, updated_by = ? WHERE id = ?')
      .bind(now(), after(row.updated_at), admin.username, id)
      .run();
  }
  await history(env, admin.username, forever ? 'delete' : 'trash', id, row.title);
  return json({ ok: true });
}

/** Back as a draft: nothing becomes public again without being asked. */
export async function restoreItem(env: Env, request: Request, admin: Admin, id: string) {
  const row = await find(env, id);
  if (!row.deleted_at) throw new HttpError(409, 'not_in_trash');
  await env.DB.prepare("UPDATE items SET deleted_at = NULL, state = 'draft', updated_at = ?, updated_by = ? WHERE id = ?")
    .bind(after(row.updated_at), admin.username, id)
    .run();
  await history(env, admin.username, 'restore', id, row.title);
  return itemResponse(env, request, id);
}

/**
 * Moves a published item one place in the list of the app, or to its top. A pinned item moves among
 * the pinned, the others among the others.
 */
export async function moveItem(env: Env, request: Request, admin: Admin, id: string) {
  const { direction } = await readJson(request);
  if (direction !== 'up' && direction !== 'down' && direction !== 'top') throw new HttpError(422, 'invalid', { field: 'direction' });
  const row = await find(env, id);
  if (row.deleted_at || row.state !== 'published') throw new HttpError(409, 'not_published');
  const mine = row.order_at ?? row.published_at!;
  const where = "state = 'published' AND deleted_at IS NULL AND pinned = ? AND id != ?";
  const key = 'COALESCE(order_at, published_at)';
  const set = env.DB.prepare('UPDATE items SET order_at = ? WHERE id = ?');
  if (direction === 'top') {
    const first = await env.DB.prepare(`SELECT MAX(${key}) AS k FROM items WHERE ${where}`).bind(row.pinned, id).first<string>('k');
    if (first && first >= mine) await set.bind(after(first), id).run();
  } else {
    const [compare, sort] = direction === 'up' ? ['>', 'ASC'] : ['<', 'DESC'];
    // The same order as the public list: the key, then the id.
    const other = await env.DB.prepare(
      `SELECT id, ${key} AS k FROM items WHERE ${where} AND (${key}, id) ${compare} (?, ?) ORDER BY k ${sort}, id ${sort} LIMIT 1`,
    )
      .bind(row.pinned, id, mine, id)
      .first<{ id: string; k: string }>();
    if (other) {
      // Two with the same key would not change places by swapping it.
      const theirs = other.k !== mine ? other.k : new Date(Date.parse(mine) + (direction === 'up' ? 1 : -1)).toISOString();
      await env.DB.batch([set.bind(theirs, id), ...(other.k !== mine ? [set.bind(mine, other.id)] : [])]);
    }
  }
  await history(env, admin.username, 'item_order', id, row.title);
  return json({ ok: true });
}

/** A draft or hidden item that publishes itself at [publishAt]; null takes the plan back. */
export async function scheduleItem(env: Env, request: Request, admin: Admin, id: string) {
  const input = await readJson(request);
  const notify = parseNotify(input.notify, admin);
  const row = await find(env, id);
  if (row.deleted_at) throw new HttpError(409, 'in_trash');
  await checkFresh(row, request, input.baseUpdatedAt);
  let publishAt: string | null = null;
  if (input.publishAt !== null) {
    const at = typeof input.publishAt === 'string' ? Date.parse(input.publishAt) : NaN;
    if (Number.isNaN(at) || at <= Date.now() || at > Date.now() + SCHEDULE_DAYS * 86400_000) {
      throw new HttpError(422, 'bad_time', { field: 'publishAt' });
    }
    if (row.state === 'published') throw new HttpError(409, 'already_published');
    const missing = missingToPublish(row.type, contentOf(row), await reviewed(row));
    if (missing.length) throw new HttpError(422, 'cannot_publish', { missing });
    publishAt = new Date(at).toISOString();
  }
  await env.DB.prepare('UPDATE items SET publish_at = ?, updated_at = ?, updated_by = ? WHERE id = ?')
    .bind(publishAt, after(row.updated_at), admin.username, id)
    .run();
  await history(env, admin.username, publishAt ? 'schedule' : 'unschedule', id, row.title);
  await withdraw(env, [id]);
  // Waits with the item, and goes when the item is published.
  if (notify && publishAt) await announce(env, [id], notify, admin.username);
  return itemResponse(env, request, id);
}

/** Publishes what is due. One that may no longer be published loses its plan and is left as it was. */
export async function runSchedule(env: Env, at = Date.now()) {
  const time = new Date(at).toISOString();
  const { results } = await env.DB.prepare(`${SELECT_ITEMS} WHERE i.publish_at IS NOT NULL AND i.publish_at <= ? AND i.deleted_at IS NULL LIMIT 20`)
    .bind(time)
    .all<Row>();
  for (const row of results) {
    const fine = !missingToPublish(row.type, contentOf(row), await reviewed(row)).length;
    // On top of the list, also when it was published once before.
    await env.DB.prepare(
      fine
        ? `UPDATE items SET state = 'published', published_at = COALESCE(published_at, ?1), order_at = ?1, publish_at = NULL,
             updated_at = ?2 WHERE id = ?3 AND updated_at = ?4`
        : 'UPDATE items SET publish_at = NULL, updated_at = ?2 WHERE ?1 IS NOT NULL AND id = ?3 AND updated_at = ?4',
    )
      .bind(time, after(row.updated_at), row.id, row.updated_at)
      .run();
    await history(env, row.updated_by, fine ? 'publish' : 'schedule_failed', row.id, row.title);
  }
}

/** One action on many items. Publishing keeps every rule of publishing one. */
export async function bulk(env: Env, request: Request, admin: Admin) {
  const { ids, action, category, notify: asked } = await readJson(request);
  const notify = parseNotify(asked, admin);
  const published: string[] = [];
  if (!Array.isArray(ids) || !ids.length || ids.length > BULK || ids.some((i) => typeof i !== 'string' || i.length > 64)) {
    throw new HttpError(422, 'invalid', { field: 'ids' });
  }
  const actions = ['publish', 'hide', 'pin', 'unpin', 'trash', 'category'] as const;
  if (!actions.includes(action as never)) throw new HttpError(422, 'invalid', { field: 'action' });
  if (action === 'category' && category !== null &&
      !(await env.DB.prepare('SELECT 1 AS x FROM categories WHERE id = ?').bind(String(category)).first())) {
    throw new HttpError(422, 'unknown_category', { field: 'category' });
  }
  const failed: { id: string; title: string; missing?: string[] }[] = [];
  let done = 0;
  for (const id of new Set(ids as string[])) {
    const row = await env.DB.prepare(`${SELECT_ITEMS} WHERE i.id = ?`).bind(id).first<Row>();
    if (!row || row.deleted_at) {
      failed.push({ id, title: row?.title ?? '' });
      continue;
    }
    let change: [string, unknown[]];
    if (action === 'publish') {
      const missing = missingToPublish(row.type, contentOf(row), await reviewed(row));
      if (missing.length) {
        failed.push({ id, title: row.title, missing });
        continue;
      }
      change = ["state = 'published', published_at = COALESCE(published_at, ?), publish_at = NULL", [now()]];
    } else if (action === 'hide') {
      // A draft was never shown: there is nothing to hide.
      if (row.state !== 'published') {
        failed.push({ id, title: row.title });
        continue;
      }
      change = ["state = 'hidden'", []];
    } else if (action === 'trash') change = ['deleted_at = ?, publish_at = NULL', [now()]];
    else if (action === 'category') {
      // The section is not part of what was reviewed.
      change = ['category = ?', [category]];
    } else change = ['pinned = ?', [action === 'pin' ? 1 : 0]];
    await env.DB.prepare(`UPDATE items SET ${change[0]}, updated_at = ?, updated_by = ? WHERE id = ? AND updated_at = ?`)
      .bind(...change[1], after(row.updated_at), admin.username, id, row.updated_at)
      .run();
    await history(env, admin.username, action === 'category' ? 'update' : (action as string), id, row.title);
    done++;
    if (action === 'publish' && row.state !== 'published') published.push(id);
  }
  // One notification for all of them.
  if (notify && published.length) {
    await withdraw(env, published);
    await announce(env, published, notify, admin.username);
    await announceDue(env);
  }
  return json({ done, failed });
}

export async function listItems(env: Env, url: URL) {
  const p = url.searchParams;
  const where = [p.get('state') === 'trash' ? 'i.deleted_at IS NOT NULL' : 'i.deleted_at IS NULL'];
  const values: unknown[] = [];
  for (const [param, column, allowed] of [
    ['state', 'i.state', ['draft', 'published', 'hidden']],
    ['type', 'i.type', ['image', 'article']],
  ] as const) {
    const value = p.get(param);
    if (value && (allowed as readonly string[]).includes(value)) {
      where.push(`${column} = ?`);
      values.push(value);
    }
  }
  const category = p.get('category');
  if (category === '-') where.push('i.category IS NULL');
  else if (category) {
    where.push('i.category = ?');
    values.push(category);
  }
  const q = searchable((p.get('q') ?? '').slice(0, 100).trim());
  if (q) {
    // instr, not LIKE: nothing to escape, and D1 limits the length of a LIKE pattern.
    where.push('instr(i.search, ?) > 0');
    values.push(q);
  }
  const size = 30;
  const page = Math.max(0, Math.trunc(Number(p.get('page') ?? 0)) || 0);
  const clause = where.join(' AND ');
  const [count, rows] = await env.DB.batch([
    env.DB.prepare(`SELECT COUNT(*) AS n FROM items i WHERE ${clause}`).bind(...values),
    env.DB.prepare(`${SELECT_ITEMS} WHERE ${clause} ORDER BY i.pinned DESC, i.updated_at DESC, i.id LIMIT ? OFFSET ?`)
      .bind(...values, size, page * size),
  ]);
  return json({
    total: (count.results[0] as { n: number }).n,
    page,
    pageSize: size,
    items: await Promise.all((rows.results as unknown as Row[]).map((r) => adminItem(r, url.origin, false))),
  });
}

export async function overview(env: Env, admin: Admin) {
  const [states, media, recent] = await env.DB.batch([
    env.DB.prepare(
      "SELECT CASE WHEN deleted_at IS NOT NULL THEN 'trash' ELSE state END AS s, COUNT(*) AS n FROM items GROUP BY s",
    ),
    env.DB.prepare('SELECT COUNT(*) AS files, COALESCE(SUM(bytes), 0) AS bytes FROM media'),
    env.DB.prepare('SELECT at, admin, action, item_id AS itemId, title FROM history ORDER BY id DESC LIMIT 6'),
  ]);
  const counts: Record<string, number> = { published: 0, draft: 0, hidden: 0, trash: 0 };
  for (const row of states.results as { s: string; n: number }[]) counts[row.s] = row.n;
  return json({
    counts,
    media: media.results[0],
    maxBytes: maxStorage(env),
    // Only admins decide on them.
    submissions: admin.role === 'admin' ? await waiting(env) : 0,
    // What others did is for admins.
    recent: admin.role === 'admin' ? recent.results : null,
  });
}

// Categories.

const categoryName = (value: unknown, field: string) => {
  const s = typeof value === 'string' ? value.trim() : '';
  if (!s || s.length > 40) throw new HttpError(422, 'invalid', { field });
  return s;
};

export async function listCategories(env: Env) {
  const { results } = await env.DB.prepare(
    `SELECT c.id, c.name_ar AS nameAr, c.name_en AS nameEn, c.sort, COUNT(i.id) AS count
     FROM categories c LEFT JOIN items i ON i.category = c.id AND i.deleted_at IS NULL
     GROUP BY c.id ORDER BY c.sort, c.id`,
  ).all();
  return json({ categories: results });
}

export async function createCategory(env: Env, request: Request, admin: Admin) {
  const body = await readJson(request);
  const nameAr = categoryName(body.nameAr, 'nameAr');
  const nameEn = categoryName(body.nameEn, 'nameEn');
  const slug = nameEn.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 32);
  const taken = slug && (await env.DB.prepare('SELECT 1 AS x FROM categories WHERE id = ?').bind(slug).first());
  const id = slug && !taken ? slug : `${slug || 'c'}-${randomHex(3)}`;
  await env.DB.prepare(
    'INSERT INTO categories (id, name_ar, name_en, sort) SELECT ?, ?, ?, COALESCE(MAX(sort), 0) + 1 FROM categories',
  )
    .bind(id, nameAr, nameEn)
    .run();
  await history(env, admin.username, 'category_add', null, nameAr);
  return json({ id }, 201);
}

export async function renameCategory(env: Env, request: Request, admin: Admin, id: string) {
  const body = await readJson(request);
  const nameAr = categoryName(body.nameAr, 'nameAr');
  const nameEn = categoryName(body.nameEn, 'nameEn');
  const done = await env.DB.prepare('UPDATE categories SET name_ar = ?, name_en = ? WHERE id = ?')
    .bind(nameAr, nameEn, id)
    .run();
  if (!done.meta.changes) throw new HttpError(404, 'not_found');
  await history(env, admin.username, 'category_rename', null, nameAr);
  return json({ ok: true });
}

export async function orderCategories(env: Env, request: Request, admin: Admin) {
  const { ids } = await readJson(request);
  if (!Array.isArray(ids) || ids.length > 100 || ids.some((i) => typeof i !== 'string')) {
    throw new HttpError(422, 'invalid', { field: 'ids' });
  }
  if (ids.length) {
    await env.DB.batch(ids.map((id, i) => env.DB.prepare('UPDATE categories SET sort = ? WHERE id = ?').bind(i + 1, id)));
  }
  await history(env, admin.username, 'category_order', null, '');
  return json({ ok: true });
}

export async function deleteCategory(env: Env, admin: Admin, id: string) {
  const used = await env.DB.prepare('SELECT 1 AS x FROM items WHERE category = ? AND deleted_at IS NULL LIMIT 1')
    .bind(id)
    .first();
  if (used) throw new HttpError(409, 'category_not_empty');
  const row = await env.DB.prepare('SELECT name_ar FROM categories WHERE id = ?').bind(id).first<{ name_ar: string }>();
  if (!row) throw new HttpError(404, 'not_found');
  await env.DB.batch([
    env.DB.prepare('UPDATE items SET category = NULL WHERE category = ?').bind(id),
    env.DB.prepare('DELETE FROM categories WHERE id = ?').bind(id),
  ]);
  await history(env, admin.username, 'category_delete', null, row.name_ar);
  return json({ ok: true });
}

// Media.

export async function uploadMedia(env: Env, request: Request) {
  const bytes = await readBytes(request, MAX_IMAGE_BYTES);
  const info = inspectImage(bytes);
  if (request.headers.get('Content-Type') !== mimeOf[info.ext]) throw new HttpError(422, 'type_mismatch');
  const sha = await hashOf(env, bytes);
  if (request.headers.get('X-Content-SHA256') !== sha) throw new HttpError(422, 'bad_hash');
  const name = await storeImage(env, bytes, info, sha);
  const origin = new URL(request.url).origin;
  return json({ name, ...mediaShape(origin, name, info.width, info.height, bytes.length) }, 201);
}

/** The daily clean-up: the trash after 30 days, and files that were uploaded and never saved. */
export async function maintain(env: Env, at = Date.now()) {
  const old = new Date(at - TRASH_DAYS * 86400_000).toISOString();
  const { results } = await env.DB.prepare('DELETE FROM items WHERE deleted_at IS NOT NULL AND deleted_at < ? RETURNING id')
    .bind(old)
    .all();
  await forget(env, at);
  const orphans = await env.DB.prepare(`SELECT name FROM media m WHERE created_at < ? AND NOT ${USED} LIMIT 200`)
    .bind(new Date(at - 86400_000).toISOString())
    .all<{ name: string }>();
  await removeMedia(env, orphans.results.map((r) => r.name));
  await env.DB.batch([
    env.DB.prepare('DELETE FROM sessions WHERE expires_at < ?').bind(new Date(at).toISOString()),
    env.DB.prepare('DELETE FROM attempts WHERE at < ?').bind(at - 3600_000),
  ]);
  return { items: results.length, media: orphans.results.length };
}
