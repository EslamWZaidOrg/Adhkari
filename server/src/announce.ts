/**
 * The one notification that tells the people of newly published items of the library. An item names
 * the notification it was told by, so that publishing it again or editing it tells nobody twice;
 * items published together share one. Only admins send, like the messages.
 */
import type { Admin, Env } from './env';
import { history } from './history';
import { HttpError, json } from './http';
import { account, PushError, send } from './push';

export const TEXT_LIMIT = 150;
const HEADING = 'المكتبة';
/** Phones on the platform of the messages whose switch for library news is on (push_sync.dart). */
const CONDITION = "'all' in topics && 'library' in topics";
const TTL = 2 * 86400_000;
/** A send that never reported back may be tried again after this long. */
const STUCK_MS = 10 * 60_000;

interface Push {
  id: string;
  text: string;
  state: 'waiting' | 'sending' | 'sent' | 'failed' | 'off';
  push_at: string | null;
  push_error: string;
  created_by: string;
}

/** The words of the notification asked for with a publishing, or null for none. */
export function parseNotify(value: unknown, admin: Admin): string | null {
  if (value === undefined || value === null || value === false) return null;
  if (admin.role !== 'admin') throw new HttpError(403, 'not_allowed');
  const raw = (value as { text?: unknown }).text;
  const text = typeof raw === 'string' ? raw.trim() : '';
  if (!text || text.length > TEXT_LIMIT || /[\u0000-\u001f\u007f]/.test(text)) {
    throw new HttpError(422, 'invalid', { field: 'notify' });
  }
  return text;
}

/**
 * Gives those of [ids] that were never told of one notification with [text]. It goes out by
 * [announceDue] once they are published. Returns its id, or null when every one was told of before.
 * The claim is one statement, so that two presses send once.
 */
export async function announce(env: Env, ids: string[], text: string, by: string): Promise<string | null> {
  if (!ids.length) return null;
  const id = crypto.randomUUID();
  const done = await env.DB.batch([
    env.DB.prepare("INSERT INTO item_pushes (id, text, state, created_at, created_by) VALUES (?, ?, 'waiting', ?, ?)")
      .bind(id, text, new Date().toISOString(), by),
    env.DB.prepare(
      `UPDATE items SET push_id = ?1 WHERE id IN (SELECT value FROM json_each(?2))
         AND (push_id IS NULL OR push_id IN (SELECT id FROM item_pushes WHERE state IN ('failed', 'off')))`,
    ).bind(id, JSON.stringify(ids)),
  ]);
  if (done[1].meta.changes) return id;
  await env.DB.prepare('DELETE FROM item_pushes WHERE id = ?').bind(id).run();
  return null;
}

/** Takes back what was not sent yet for [ids]: a plan was cancelled or changed. */
export async function withdraw(env: Env, ids: string[]) {
  await env.DB.batch([
    env.DB.prepare(
      `UPDATE items SET push_id = NULL WHERE id IN (SELECT value FROM json_each(?))
         AND push_id IN (SELECT id FROM item_pushes WHERE state = 'waiting')`,
    ).bind(JSON.stringify(ids)),
    env.DB.prepare("DELETE FROM item_pushes WHERE state = 'waiting' AND NOT EXISTS (SELECT 1 FROM items WHERE push_id = item_pushes.id)"),
  ]);
}

/** Sends a claimed row and writes down what came of it. */
async function deliver(env: Env, push: Push, ids: string[], at: number, by: string) {
  const a = account(env);
  let state: Push['state'] = 'sent';
  let error = '';
  if (!a) state = 'off';
  else {
    try {
      await send(a, {
        condition: CONDITION,
        title: HEADING,
        body: push.text,
        id: push.id,
        action: ids.length === 1 ? `item:${ids[0]}` : 'screen:onlineLibrary',
        until: at + TTL,
      }, at);
    } catch (e) {
      state = 'failed';
      error = e instanceof PushError ? e.message : 'network';
    }
  }
  await env.DB.prepare('UPDATE item_pushes SET state = ?, push_error = ? WHERE id = ?').bind(state, error, push.id).run();
  await history(env, by, state === 'sent' ? 'item_push' : 'item_push_failed', ids.length === 1 ? ids[0] : null, push.text);
}

const publishedOf = async (env: Env, pushId: string) =>
  (await env.DB.prepare("SELECT id FROM items WHERE push_id = ? AND state = 'published' AND deleted_at IS NULL")
    .bind(pushId)
    .all<{ id: string }>()).results.map((r) => r.id);

/** Sends what waits for nothing any more. Claimed first, so that two runs never send twice. */
export async function announceDue(env: Env, at = Date.now()) {
  const { results } = await env.DB.prepare(
    `SELECT * FROM item_pushes p WHERE state = 'waiting'
       AND NOT EXISTS (SELECT 1 FROM items WHERE push_id = p.id AND publish_at IS NOT NULL AND deleted_at IS NULL) LIMIT 10`,
  ).all<Push>();
  for (const push of results) {
    const ids = await publishedOf(env, push.id);
    if (!ids.length) {
      // Its plan failed, or the item left before its time.
      await env.DB.batch([
        env.DB.prepare('UPDATE items SET push_id = NULL WHERE push_id = ?').bind(push.id),
        env.DB.prepare("DELETE FROM item_pushes WHERE id = ? AND state = 'waiting'").bind(push.id),
      ]);
      continue;
    }
    const claimed = await env.DB.prepare("UPDATE item_pushes SET state = 'sending', push_at = ? WHERE id = ? AND state = 'waiting'")
      .bind(new Date(at).toISOString(), push.id)
      .run();
    if (claimed.meta.changes) await deliver(env, push, ids, at, push.created_by);
  }
}

/** "Send the notification again", for one that failed or was never set up. */
export async function announceAgain(env: Env, admin: Admin, itemId: string, at = Date.now()) {
  const push = await env.DB.prepare('SELECT p.* FROM items i JOIN item_pushes p ON p.id = i.push_id WHERE i.id = ?')
    .bind(itemId)
    .first<Push>();
  const stuck = push?.state === 'sending' && at - Date.parse(push.push_at ?? '') > STUCK_MS;
  const ids = push ? await publishedOf(env, push.id) : [];
  if (!push || !ids.length || !(push.state === 'failed' || push.state === 'off' || stuck)) {
    throw new HttpError(409, 'nothing_to_send');
  }
  if (!account(env)) throw new HttpError(409, 'push_not_set_up');
  const claimed = await env.DB.prepare(
    "UPDATE item_pushes SET state = 'sending', push_at = ? WHERE id = ? AND state = ? AND push_at IS ?",
  )
    .bind(new Date(at).toISOString(), push.id, push.state, push.push_at)
    .run();
  if (!claimed.meta.changes) throw new HttpError(409, 'conflict_message');
  await deliver(env, push, ids, at, admin.username);
  return json({ ok: true });
}
