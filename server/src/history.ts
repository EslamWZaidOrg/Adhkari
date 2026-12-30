import type { Env } from './env';
import { json, now } from './http';

export const KEEP = 200;

/** Autosave would fill the history, so repeated edits of one item within ten minutes are one row. */
export async function history(env: Env, admin: string, action: string, itemId: string | null, title: string) {
  const time = now();
  if (action === 'update') {
    const last = await env.DB.prepare('SELECT id, at, admin, action, item_id FROM history ORDER BY id DESC LIMIT 1')
      .first<{ id: number; at: string; admin: string; action: string; item_id: string }>();
    if (
      last && last.action === action && last.admin === admin && last.item_id === itemId &&
      Date.parse(time) - Date.parse(last.at) < 600_000
    ) {
      await env.DB.prepare('UPDATE history SET at = ?, title = ? WHERE id = ?').bind(time, title, last.id).run();
      return;
    }
  }
  await env.DB.batch([
    env.DB.prepare('INSERT INTO history (at, admin, action, item_id, title) VALUES (?, ?, ?, ?, ?)')
      .bind(time, admin, action, itemId, title),
    env.DB.prepare(`DELETE FROM history WHERE id <= (SELECT MAX(id) FROM history) - ${KEEP}`),
  ]);
}

export async function listHistory(env: Env) {
  const { results } = await env.DB.prepare(
    `SELECT at, admin, action, item_id AS itemId, title FROM history ORDER BY id DESC LIMIT ${KEEP}`,
  ).all();
  return json({ history: results });
}
