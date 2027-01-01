// A picture for a reciter, by the number mp3quran.net gives him. Nothing is published without
// saying where it comes from or who allowed it.
import { keep } from './app';
import type { Admin, Env } from './env';
import { dropUnused } from './files';
import { history } from './history';
import { HttpError, json, now, readJson } from './http';
import names from './reciters.json';
import { MEDIA_NAME } from './validate';

const reciters: Record<string, { ar: string; en: string }> = names;

export const SOURCE_LIMIT = 300;
export const PICTURE_SIDE = 512;
/** The document of the app has a size limit in every released copy. */
export const PICTURES = 60;

export interface Picture {
  image: string;
  /** Where it comes from, or who allowed it. */
  source: string;
  by: string;
  at: string;
}

export async function reciterPictures(env: Env): Promise<Record<string, Picture>> {
  const kept = await env.DB.prepare("SELECT v FROM meta WHERE k = 'reciter_pictures'").first<string>('v');
  return kept ? (JSON.parse(kept) as Record<string, Picture>) : {};
}

export async function list(env: Env, url: URL) {
  const pictures = await reciterPictures(env);
  return json({
    reciters: Object.entries(reciters)
      .map(([id, n]) => ({
        id: Number(id),
        nameAr: n.ar,
        nameEn: n.en,
        ...(pictures[id] && { picture: `${url.origin}/media/${pictures[id].image}`, source: pictures[id].source, by: pictures[id].by }),
      }))
      .sort((a, b) => a.nameAr.localeCompare(b.nameAr, 'ar')),
  });
}

/** A checked picture: uploaded, and small. */
async function usable(env: Env, name: unknown): Promise<string> {
  const row =
    typeof name === 'string' && MEDIA_NAME.test(name)
      ? await env.DB.prepare('SELECT width, height FROM media WHERE name = ?').bind(name).first<{ width: number; height: number }>()
      : null;
  if (!row) throw new HttpError(422, 'unknown_media', { field: 'image' });
  if (row.width > PICTURE_SIDE || row.height > PICTURE_SIDE) throw new HttpError(422, 'image_too_big', { field: 'image' });
  return name as string;
}

export async function set(env: Env, request: Request, admin: Admin, id: string) {
  if (!Object.hasOwn(reciters, id)) throw new HttpError(404, 'not_found');
  const input = await readJson(request);
  const source = typeof input.source === 'string' ? input.source.trim() : '';
  if (!source) throw new HttpError(422, 'required', { field: 'source' });
  if (source.length > SOURCE_LIMIT) throw new HttpError(422, 'too_long', { field: 'source' });
  const pictures = await reciterPictures(env);
  const old = pictures[id]?.image;
  // Only the words changed: the picture stays.
  const image = input.image === undefined && old ? old : await usable(env, input.image);
  pictures[id] = { image, source, by: admin.username, at: now() };
  if (Object.keys(pictures).length > PICTURES) throw new HttpError(422, 'too_many');
  await keep(env, 'reciter_pictures', pictures);
  if (old && old !== image) await dropUnused(env, [old]);
  await history(env, admin.username, 'reciter_picture', null, reciters[id].ar);
  return json({ ok: true });
}

export async function remove(env: Env, admin: Admin, id: string) {
  const pictures = await reciterPictures(env);
  const old = pictures[id];
  if (!old) throw new HttpError(404, 'not_found');
  delete pictures[id];
  await keep(env, 'reciter_pictures', pictures);
  await dropUnused(env, [old.image]);
  await history(env, admin.username, 'reciter_picture_remove', null, reciters[id]?.ar ?? id);
  return json({ ok: true });
}

export async function restorePictures(env: Env, input: unknown) {
  const out: Record<string, Picture> = {};
  for (const [id, raw] of Object.entries((input ?? {}) as Record<string, Partial<Picture>>).slice(0, PICTURES)) {
    if (!Object.hasOwn(reciters, id) || typeof raw?.source !== 'string' || !raw.source.trim()) continue;
    try {
      out[id] = {
        image: await usable(env, raw.image),
        source: raw.source.slice(0, SOURCE_LIMIT),
        by: String(raw.by ?? '').slice(0, 40),
        at: String(raw.at ?? now()).slice(0, 30),
      };
    } catch (e) {
      if (!(e instanceof HttpError)) throw e;
    }
  }
  await keep(env, 'reciter_pictures', out);
}
