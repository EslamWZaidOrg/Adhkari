import { describe, expect, it } from 'vitest';
import { cairoDay, count, daysBefore, popular, stats } from '../src/stats';
import content from '../../content/adhkar.json';
import { textsOf } from '../scripts/texts.mjs';
import adhkar from '../src/adhkar_texts.json';
import { article, call, ORIGIN, publish, signIn, testEnv } from './helpers';

const report = (extra: Record<string, unknown> = {}) => ({ schema: 1, install: false, open: false, shares: {}, ...extra });

/** As the app sends it: no cookie, Origin or X-Adhkari. */
const send = (body: unknown, headers?: Record<string, string>) =>
  call('/v1/count', { method: 'POST', body, csrf: false, headers });

const rows = async () =>
  (await testEnv.DB.prepare('SELECT day, kind, item, count FROM counts ORDER BY day, kind, item').all()).results;

const add = (day: string, kind: string, item: string, n: number) =>
  testEnv.DB.prepare('INSERT INTO counts (day, kind, item, count) VALUES (?, ?, ?, ?)').bind(day, kind, item, n).run();

const forget = () => testEnv.DB.prepare("DELETE FROM meta WHERE k = 'popular'").run();
const popularItems = async () => {
  await forget();
  return ((await (await call('/v1/popular')).json()) as any).items;
};

describe('the day', () => {
  it('is that of Cairo, in summer and winter', () => {
    expect(cairoDay(Date.parse('2026-01-10T21:59:00Z'))).toBe('2026-01-10');
    expect(cairoDay(Date.parse('2026-01-10T22:00:00Z'))).toBe('2026-01-11');
    expect(cairoDay(Date.parse('2026-07-10T21:00:00Z'))).toBe('2026-07-11');
    expect(daysBefore('2026-03-01', 1)).toBe('2026-02-28');
  });
});

describe('POST /v1/count', () => {
  it('adds up daily totals without a session or CSRF headers', async () => {
    const first = await send(report({ install: true, open: true, shares: { 'hadith-65928': 2, app: 1 } }));
    expect(first.status).toBe(204);
    expect(first.headers.get('Set-Cookie')).toBeNull();
    expect((await send(report({ open: true, shares: { 'hadith-65928': 100 } }))).status).toBe(204);
    expect((await send(report())).status).toBe(204);
    const day = cairoDay();
    expect(await rows()).toEqual([
      { day, kind: 'install', item: '', count: 1 },
      { day, kind: 'open', item: '', count: 2 },
      { day, kind: 'share', item: 'app', count: 1 },
      { day, kind: 'share', item: 'hadith-65928', count: 102 },
    ]);
  });

  it('takes 50 ids of 80 characters at most', async () => {
    const ids = (n: number) => Object.fromEntries(Array.from({ length: n }, (_, i) => [`id-${i}`, 1]));
    expect((await send(report({ shares: ids(50) }))).status).toBe(204);
    expect((await send(report({ shares: { ['a'.repeat(80)]: 1, 'lib:A_b-9': 1 } }))).status).toBe(204);
    expect((await send(report({ shares: ids(51) }))).status).toBe(400);
  });

  it('refuses anything else with 400 and stores nothing', async () => {
    const bad: unknown[] = [
      {},
      [],
      report({ schema: 2 }),
      report({ install: 1 }),
      report({ open: 'yes' }),
      report({ device: 'abc' }),
      report({ shares: [] }),
      report({ shares: null }),
      report({ shares: { '': 1 } }),
      report({ shares: { 'a b': 1 } }),
      report({ shares: { 'نص': 1 } }),
      report({ shares: { ['a'.repeat(81)]: 1 } }),
      report({ shares: { a: 0 } }),
      report({ shares: { a: 101 } }),
      report({ shares: { a: 1.5 } }),
      report({ shares: { a: '1' } }),
      report({ shares: { a: 1, b: -1 } }),
      { schema: 1, install: false, open: false },
    ];
    for (const body of bad) expect((await send(body)).status, JSON.stringify(body)).toBe(400);
    expect((await send(report({ open: true }), { 'Content-Type': 'text/plain' })).status).toBe(400);
    const large = new TextEncoder().encode(JSON.stringify(report({ open: true })) + ' '.repeat(4096));
    expect((await send(large, { 'Content-Type': 'application/json' })).status).toBe(400);
    expect((await send(new TextEncoder().encode('{'), { 'Content-Type': 'application/json' })).status).toBe(400);
    expect(await rows()).toEqual([]);
  });

  it('counts on the day of Cairo', async () => {
    const request = new Request(`${ORIGIN}/v1/count`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(report({ open: true })),
    });
    await count(testEnv, request, Date.parse('2026-12-31T22:30:00Z'));
    expect(await rows()).toEqual([{ day: '2027-01-01', kind: 'open', item: '', count: 1 }]);
  });

  it('is POST only, and leaves the admin checks as they were', async () => {
    const get = await call('/v1/count');
    expect([get.status, get.headers.get('Allow')]).toEqual([405, 'POST']);
    expect((await call('/v1/popular', { method: 'POST', body: {} })).status).toBe(405);
    const c = await signIn();
    const forged = await call('/admin/api/categories', { method: 'POST', body: {}, cookie: c.cookie, csrf: false });
    expect(forged.status).toBe(403);
  });
});

describe('GET /v1/popular', () => {
  it('is empty at first', async () => {
    expect(await (await call('/v1/popular')).json()).toEqual({ schema: 1, items: [] });
  });

  it('ranks 14 days, without the app, rare ids and unpublished library items', async () => {
    const c = await signIn();
    const shown = await publish(c);
    const hidden = await publish(c);
    const draft = (await c.api('POST', 'items', article())).item;
    const today = cairoDay();
    await add(today, 'share', 'app', 500);
    await add(today, 'share', 'hadith-1', 2);
    await add(daysBefore(today, 13), 'share', 'hadith-1', 2);
    await add(today, 'share', 'hadith-2', 2);
    await add(daysBefore(today, 14), 'share', 'hadith-2', 50);
    await add(today, 'share', `lib:${shown.id}`, 9);
    await add(today, 'share', `lib:${hidden.id}`, 8);
    await add(today, 'share', `lib:${draft.id}`, 7);
    await add(today, 'share', 'lib:unknown', 6);
    expect(await popularItems()).toEqual([
      { id: `lib:${shown.id}`, count: 9 },
      { id: `lib:${hidden.id}`, count: 8 },
      { id: 'hadith-1', count: 4 },
    ]);
    // Hidden after the totals were kept: gone at once.
    await c.api('POST', `items/${hidden.id}/state`, { state: 'hidden', baseUpdatedAt: hidden.updatedAt });
    const after = (await (await call('/v1/popular')).json()) as any;
    expect(after.items.map((i: any) => i.id)).toEqual([`lib:${shown.id}`, 'hadith-1']);
  });

  it('gives 20 at most', async () => {
    for (let i = 0; i < 25; i++) await add(cairoDay(), 'share', `id-${String(i).padStart(2, '0')}`, 3 + i);
    const items = await popularItems();
    expect(items.length).toBe(20);
    expect(items[0]).toEqual({ id: 'id-24', count: 27 });
  });

  it('keeps the totals for an hour, and caches with an ETag', async () => {
    const today = cairoDay();
    await add(today, 'share', 'a', 3);
    const at = Date.parse(`${today}T10:00:00Z`);
    const ask = async (time: number) =>
      ((await (await popular(testEnv, new Request(`${ORIGIN}/v1/popular`), time)).json()) as any).items.length;
    expect(await ask(at)).toBe(1);
    await add(today, 'share', 'b', 3);
    expect(await ask(at + 3599_000)).toBe(1);
    expect(await ask(at + 3600_000)).toBe(2);
    const first = await call('/v1/popular');
    expect(first.headers.get('Cache-Control')).toBe('public, max-age=0, must-revalidate');
    expect(first.headers.get('Access-Control-Allow-Origin')).toBe('*');
    const again = await call('/v1/popular', { headers: { 'If-None-Match': first.headers.get('ETag')! } });
    expect(again.status).toBe(304);
  });
});

describe('statistics', () => {
  it('are for a signed-in admin only', async () => {
    const r = await call('/admin/api/stats');
    expect(r.status).toBe(401);
    expect(await r.json()).toEqual({ error: 'signed_out' });
    expect((await call('/admin/api/stats', { cookie: '__Host-session=nonsense' })).status).toBe(401);
    const c = await signIn();
    const empty = await c.api('GET', 'stats');
    expect(empty).toMatchObject({
      today: cairoDay(),
      installs: { today: 0, week: 0, total: 0 },
      active: { today: 0, average7: 0 },
      shares: { today: 0, week: 0, total: 0 },
      top: [],
    });
    expect(empty.days.length).toBe(30);
  });

  it('adds up today, seven days, thirty days and all time', async () => {
    const c = await signIn();
    const item = await publish(c, article({ title: 'عنوان تجريبي' }));
    const today = '2026-12-30';
    await add(today, 'install', '', 1);
    await add(daysBefore(today, 6), 'install', '', 2);
    await add(daysBefore(today, 7), 'install', '', 4);
    await add(today, 'open', '', 10);
    await add(daysBefore(today, 6), 'open', '', 4);
    await add(daysBefore(today, 29), 'open', '', 7);
    await add(daysBefore(today, 30), 'open', '', 100);
    await add(today, 'share', 'app', 1);
    await add(daysBefore(today, 40), 'share', `lib:${item.id}`, 5);
    await add(today, 'share', 'hadith-1', 2);
    const data = (await (await stats(testEnv, Date.parse(`${today}T12:00:00Z`))).json()) as any;
    expect(data.installs).toEqual({ today: 1, week: 3, total: 7 });
    expect(data.active).toEqual({ today: 10, average7: 2 });
    expect(data.days.length).toBe(30);
    expect(data.days[0]).toEqual({ day: '2026-12-01', active: 7 });
    expect(data.days[29]).toEqual({ day: today, active: 10 });
    expect(data.shares).toEqual({ today: 3, week: 3, total: 8 });
    expect(data.top).toEqual([
      { id: `lib:${item.id}`, count: 5, title: 'عنوان تجريبي', text: null, source: null, how: [] },
      { id: 'hadith-1', count: 2, title: null, text: null, source: null, how: [] },
      { id: 'app', count: 1, title: null, text: null, source: null, how: [] },
    ]);
  });

  it('gives the words of a dhikr and how it was shared', async () => {
    const c = await signIn();
    expect((await send(report({ shares: { 'hadith-65906@copy': 1, 'hadith-65906@whatsapp': 3 } }))).status).toBe(204);
    expect((await send(report({ shares: { 'hadith-65906': 1 } }))).status).toBe(204);
    const data = await c.api('GET', 'stats');
    expect(data.top).toEqual([
      {
        id: 'hadith-65906',
        count: 5,
        title: null,
        text: adhkar['hadith-65906'].text,
        source: adhkar['hadith-65906'].source,
        how: [{ how: 'whatsapp', count: 3 }, { how: 'copy', count: 1 }],
      },
    ]);
    expect(await popularItems()).toEqual([{ id: 'hadith-65906', count: 5 }]);
  });

  it('keeps the words as the app has them', async () => {
    expect(adhkar).toEqual(textsOf(content));
  });
});
