/**
 * Picture files and who still uses them. A file is kept while an item, a waiting submission or a
 * reciter picture names it.
 */
import type { Env } from './env';
import { HttpError, sha256 } from './http';
import { mimeOf, type ImageInfo } from './images';
import { mediaStore } from './media_store';

/** Above this, hashing is done where there is CPU time to spare. */
export const HASH_HERE_BYTES = 512 * 1024;

/** A little under the 1 GB that KV gives for free. */
export const maxStorage = (env: Env) => Number(env.MAX_STORAGE_BYTES ?? 950_000_000);

export const hashOf = (env: Env, bytes: Uint8Array<ArrayBuffer>): Promise<string> =>
  bytes.length <= HASH_HERE_BYTES ? sha256(bytes) : env.HASHER.get(env.HASHER.idFromName('media')).digest(bytes);

/** Writes a checked picture and its row, and returns its name. */
export async function storeImage(env: Env, bytes: Uint8Array<ArrayBuffer>, info: ImageInfo, sha: string): Promise<string> {
  const name = `${sha}.${info.ext}`;
  const used = await env.DB.prepare('SELECT COALESCE(SUM(bytes), 0) AS n FROM media WHERE name != ?')
    .bind(name)
    .first<number>('n');
  if (used! + bytes.length > maxStorage(env)) throw new HttpError(507, 'storage_full');
  // A file already here is not written again: the free plan counts writes.
  if (!(await env.DB.prepare('SELECT 1 AS x FROM media WHERE name = ?').bind(name).first())) {
    await mediaStore(env).put(name, bytes, mimeOf[info.ext]);
  }
  await env.DB.prepare(
    `INSERT INTO media (name, width, height, bytes, created_at) VALUES (?, ?, ?, ?, ?)
     ON CONFLICT (name) DO UPDATE SET created_at = excluded.created_at`,
  )
    .bind(name, info.width, info.height, bytes.length, new Date().toISOString())
    .run();
  return name;
}

/** In SQL: whether the media row `m` is used by anything. */
export const USED = `(EXISTS (SELECT 1 FROM items WHERE image = m.name) OR EXISTS (SELECT 1 FROM items WHERE thumb = m.name)
  OR EXISTS (SELECT 1 FROM submissions WHERE image = m.name)
  OR EXISTS (SELECT 1 FROM meta WHERE k = 'reciter_pictures' AND instr(v, m.name) > 0))`;

export async function removeMedia(env: Env, names: string[]) {
  if (!names.length) return;
  await env.DB.batch(names.map((n) => env.DB.prepare('DELETE FROM media WHERE name = ?').bind(n)));
  await mediaStore(env).delete(names);
}

/** Removes those of [names] that nothing uses any more. */
export async function dropUnused(env: Env, names: (string | null)[]) {
  const unused: string[] = [];
  for (const name of new Set(names)) {
    if (!name) continue;
    const row = await env.DB.prepare(`SELECT ${USED} AS used FROM media m WHERE m.name = ?`).bind(name).first<{ used: number }>();
    if (row && !row.used) unused.push(name);
  }
  await removeMedia(env, unused);
}
