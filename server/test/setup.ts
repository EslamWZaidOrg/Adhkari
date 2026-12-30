import { applyD1Migrations } from 'cloudflare:test';
import { env } from 'cloudflare:workers';
import { beforeEach } from 'vitest';

beforeEach(async () => {
  const e = env as unknown as { DB: D1Database; MEDIA: R2Bucket; MIGRATIONS: Parameters<typeof applyD1Migrations>[1] };
  await applyD1Migrations(e.DB, e.MIGRATIONS);
  await e.DB.batch(
    ['history', 'items', 'media', 'categories', 'sessions', 'admins', 'attempts', 'meta'].map((t) =>
      e.DB.prepare(`DELETE FROM ${t}`),
    ),
  );
  const list = await e.MEDIA.list();
  if (list.objects.length) await e.MEDIA.delete(list.objects.map((o) => o.key));
});
