import { applyD1Migrations } from 'cloudflare:test';
import { env } from 'cloudflare:workers';
import { beforeEach } from 'vitest';

beforeEach(async () => {
  const e = env as unknown as { DB: D1Database; MEDIA_KV: KVNamespace; MIGRATIONS: Parameters<typeof applyD1Migrations>[1] };
  await applyD1Migrations(e.DB, e.MIGRATIONS);
  await e.DB.batch(
    ['submissions', 'submit_attempts', 'messages', 'review_rows', 'counts', 'phones', 'item_pushes', 'history', 'items', 'media', 'categories', 'sessions', 'admins', 'attempts', 'meta'].map((t) =>
      e.DB.prepare(`DELETE FROM ${t}`),
    ),
  );
  for (const key of (await e.MEDIA_KV.list()).keys) await e.MEDIA_KV.delete(key.name);
});
