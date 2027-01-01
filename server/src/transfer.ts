import { exportApp, importApp } from './app';
import type { Admin, Env } from './env';
import { history } from './history';
import { HttpError, json, now, readJson } from './http';
import { contentHash, missingToPublish, parseContent, searchable, type Block } from './validate';
import type { Row } from './public';

export const IMPORT_ITEMS = 10;
export const EXPORT_ITEMS = 100;

/**
 * Everything except accounts, sessions and the history, [EXPORT_ITEMS] items at a time so that one
 * request stays within the CPU time of the free plan. The first page has the categories and media.
 */
export async function exportData(env: Env, url: URL) {
  const page = Math.max(0, Math.trunc(Number(url.searchParams.get('page') ?? 0)) || 0);
  const [categories, items, media] = await env.DB.batch([
    env.DB.prepare('SELECT id, name_ar AS nameAr, name_en AS nameEn, sort FROM categories ORDER BY sort, id'),
    env.DB.prepare('SELECT * FROM items ORDER BY created_at, id LIMIT ? OFFSET ?').bind(EXPORT_ITEMS + 1, page * EXPORT_ITEMS),
    // What waits in the queue is not part of the library, so its pictures stay out.
    env.DB.prepare(`SELECT name, width, height, bytes FROM media m WHERE NOT EXISTS (SELECT 1 FROM submissions WHERE image = m.name)
      OR EXISTS (SELECT 1 FROM items WHERE image = m.name) OR EXISTS (SELECT 1 FROM items WHERE thumb = m.name) ORDER BY name`),
  ]);
  const data = {
    schema: 1,
    kind: 'adhkari-library',
    exportedAt: now(),
    categories: page ? [] : categories.results,
    ...(page ? {} : { app: await exportApp(env) }),
    items: (items.results.slice(0, EXPORT_ITEMS) as unknown as Row[]).map((r) => ({
      id: r.id,
      type: r.type,
      category: r.category,
      title: r.title,
      summary: r.summary,
      source: r.source,
      sourceUrl: r.source_url,
      reviewedBy: r.reviewed_by,
      religious: r.religious === 1,
      reviewHash: r.review_hash,
      image: r.image,
      thumb: r.thumb,
      body: JSON.parse(r.body) as Block[],
      state: r.state,
      pinned: r.pinned === 1,
      publishedAt: r.published_at,
      orderAt: r.order_at,
      publishAt: r.publish_at,
      createdAt: r.created_at,
      updatedAt: r.updated_at,
      deletedAt: r.deleted_at,
    })),
    media: page ? [] : (media.results as { name: string }[]).map((m) => ({ ...m, url: `${url.origin}/media/${m.name}` })),
    next: items.results.length > EXPORT_ITEMS ? page + 1 : null,
  };
  return json(data);
}

const date = (v: unknown) => (typeof v === 'string' && !Number.isNaN(Date.parse(v)) ? new Date(v).toISOString() : null);

/** One part of a backup. Media are uploaded first, through the same checks as any picture. */
export async function importData(env: Env, request: Request, admin: Admin) {
  const body = await readJson(request, 25_000_000);
  const categories = Array.isArray(body.categories) ? body.categories : [];
  const items = Array.isArray(body.items) ? body.items : [];
  if (categories.length > 100 || items.length > IMPORT_ITEMS) throw new HttpError(422, 'too_many');
  const result = { added: 0, updated: 0, skipped: 0, drafted: 0, errors: [] as { id: string; error: string }[] };

  for (const c of categories as Record<string, unknown>[]) {
    const { id, nameAr, nameEn, sort } = c;
    if (typeof id !== 'string' || !/^[a-z0-9-]{1,40}$/.test(id) || typeof nameAr !== 'string' || typeof nameEn !== 'string') {
      continue;
    }
    await env.DB.prepare('INSERT OR IGNORE INTO categories (id, name_ar, name_en, sort) VALUES (?, ?, ?, ?)')
      .bind(id, nameAr.slice(0, 40), nameEn.slice(0, 40), Number(sort) || 0)
      .run();
  }

  for (const raw of items as Record<string, unknown>[]) {
    const id = typeof raw?.id === 'string' ? raw.id : '';
    try {
      if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(id)) throw new HttpError(422, 'bad_id');
      const type = raw.type === 'image' ? 'image' : raw.type === 'article' ? 'article' : null;
      if (!type) throw new HttpError(422, 'invalid');
      const exists = await env.DB.prepare('SELECT 1 AS x FROM items WHERE id = ?').bind(id).first();
      if (exists && body.overwrite !== true) {
        result.skipped++;
        continue;
      }
      const c = parseContent(raw, type);
      for (const name of [c.image, c.thumb]) {
        if (name && !(await env.DB.prepare('SELECT 1 AS x FROM media WHERE name = ?').bind(name).first())) {
          throw new HttpError(422, 'unknown_media');
        }
      }
      if (c.category && !(await env.DB.prepare('SELECT 1 AS x FROM categories WHERE id = ?').bind(c.category).first())) {
        c.category = null;
      }
      const hash = await contentHash(c);
      const review = raw.reviewHash === hash ? hash : null;
      let state = raw.state === 'published' || raw.state === 'hidden' ? raw.state : 'draft';
      if (state === 'published' && missingToPublish(type, c, review !== null).length) {
        state = 'draft';
        result.drafted++;
      }
      const time = now();
      const publishedAt = date(raw.publishedAt) ?? (state === 'published' ? time : null);
      await env.DB.prepare(
        `INSERT OR REPLACE INTO items (id, type, category, title, summary, source, source_url, reviewed_by, religious,
           review_hash, image, thumb, body, search, state, pinned, published_at, created_at, updated_at, updated_by, deleted_at,
           order_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      )
        .bind(
          id, type, c.category, c.title, c.summary, c.source, c.sourceUrl, c.reviewedBy, c.religious ? 1 : 0, review,
          c.image, c.thumb, JSON.stringify(c.body), searchable(`${c.title}\n${c.summary}`), state,
          raw.pinned === true ? 1 : 0, publishedAt, date(raw.createdAt) ?? time, time, admin.username, date(raw.deletedAt),
          date(raw.orderAt),
        )
        .run();
      result[exists ? 'updated' : 'added']++;
    } catch (e) {
      if (!(e instanceof HttpError)) throw e;
      result.errors.push({ id: id.slice(0, 40), error: e.code });
    }
  }
  const app = body.app ? await importApp(env, admin, body.app, body.overwrite === true) : null;
  if (result.added + result.updated + (app?.messages ?? 0)) {
    await history(env, admin.username, 'import', null, `${result.added + result.updated + (app?.messages ?? 0)}`);
  }
  return json({ ...result, ...(app && { app }) });
}

