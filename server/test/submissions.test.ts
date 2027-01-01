import { describe, expect, it } from 'vitest';
import { maintain } from '../src/admin';
import { addressGroup, SEND_LIMITS } from '../src/submissions';
import { call, jpeg, png, signIn, testEnv } from './helpers';

// Neutral words only: no religious text belongs in a test.
const words = (extra: Record<string, unknown> = {}) => ({
  schema: 1,
  kind: 'text',
  type: 'saying',
  title: 'عنوان تجريبي',
  text: 'نص تجريبي',
  source: 'مصدر تجريبي',
  agree: true,
  website: '',
  ...extra,
});

const app = { 'X-Adhkari': '1' };

const send = (body: unknown, { ip = '10.0.0.9', headers = app as Record<string, string> } = {}) =>
  call('/v1/submissions', { method: 'POST', body, ip, csrf: false, headers });

async function sent(body: unknown = words(), ip?: string): Promise<string> {
  const r = await send(body, { ip });
  const data = (await r.json()) as any;
  expect(r.status, JSON.stringify(data)).toBe(201);
  return data.id;
}

function sendPicture(picture: Uint8Array, extra: Record<string, unknown> = {}, ip = '10.0.0.9') {
  const form = new FormData();
  form.set('fields', JSON.stringify({ schema: 1, kind: 'image', title: 'صورة تجريبية', source: 'مصدر', agree: true, ...extra }));
  form.set('picture', new File([picture as Uint8Array<ArrayBuffer>], 'a', { type: 'image/png' }));
  const request = new Request('https://library.test/v1/submissions', { method: 'POST', body: form });
  return request.arrayBuffer().then((body) =>
    call('/v1/submissions', {
      method: 'POST',
      body: new Uint8Array(body),
      ip,
      csrf: false,
      headers: { ...app, 'Content-Type': request.headers.get('Content-Type')! },
    }),
  );
}

const states = async (...ids: string[]) => ((await (await call(`/v1/submissions?ids=${ids.join(',')}`)).json()) as any).items;

const rows = async () => (await testEnv.DB.prepare('SELECT * FROM submissions').all()).results as any[];

describe('sending', () => {
  it('waits for an admin and shows nothing to anybody', async () => {
    const id = await sent();
    expect(await states(id)).toEqual([{ id, state: 'pending' }]);
    const library = (await (await call('/v1/library')).json()) as any;
    expect(library.items).toEqual([]);
    expect(JSON.stringify(await rows())).not.toContain('10.0.0.9');
  });

  it('takes only the app: no browser page, no other field, a source always', async () => {
    expect((await send(words(), { headers: {} })).status).toBe(403);
    expect((await send(words(), { headers: { ...app, Origin: 'https://other.example' } })).status).toBe(403);
    expect((await send(words({ extra: 1 }))).status).toBe(422);
    expect((await send(words({ source: '  ' }))).status).toBe(422);
    expect((await send(words({ agree: false }))).status).toBe(422);
    expect((await send(words({ type: 'verse' }))).status).toBe(422);
    expect((await send(words({ text: 'x'.repeat(SEND_LIMITS.text + 1) }))).status).toBe(422);
    expect((await send(words({ text: 'x'.repeat(40_000) }))).status).toBe(413);
    expect(await rows()).toEqual([]);
  });

  it('tells a program that filled the hidden field that all went well, and keeps nothing', async () => {
    expect((await send(words({ website: 'http://spam.example' }))).status).toBe(201);
    expect(await rows()).toEqual([]);
  });

  it('limits one address, counts an IPv6 /64 as one, and caps the queue', async () => {
    for (let i = 0; i < SEND_LIMITS.perQuarter; i++) await sent();
    const refused = await send(words());
    expect(refused.status).toBe(429);
    expect(refused.headers.get('Retry-After')).toBe('900');
    await sent(words(), '10.0.0.10');
    expect(addressGroup('2001:db8:1:2:aaaa::1')).toBe(addressGroup('2001:0db8:0001:0002::9'));
    expect(addressGroup('2001:db8:1:3::1')).not.toBe(addressGroup('2001:db8:1:2::1'));

    const old = new Date().toISOString();
    await testEnv.DB.batch(
      Array.from({ length: SEND_LIMITS.waiting }, (_, i) =>
        testEnv.DB.prepare("INSERT INTO submissions (id, kind, created_at) VALUES (?, 'text', ?)").bind(`full-${i}`, old),
      ),
    );
    expect((await send(words(), { ip: '10.0.0.11' })).status).toBe(503);
  });

  it('is turned off by its switch, reports are not', async () => {
    const admin = await signIn();
    await admin.api('PUT', 'app/switches', { switches: { submissions: { on: false, reasonAr: 'سبب تجريبي' } } });
    const r = await send(words());
    expect([r.status, ((await r.json()) as any).error]).toEqual([503, 'off']);
    const { item } = await admin.api('POST', 'items', {
      type: 'article', title: 'عنوان', religious: false, body: [{ t: 'p', text: 'نص' }],
    });
    await admin.api('POST', `items/${item.id}/state`, { state: 'published', baseUpdatedAt: item.updatedAt });
    await sent({ schema: 1, kind: 'report', itemId: item.id, reason: 'wrong_source', note: 'ملاحظة' });
  });

  it('takes one checked picture, private until it is approved', async () => {
    expect((await sendPicture(jpeg(10, 10, true))).status).toBe(422);
    expect((await sendPicture(new Uint8Array([1, 2, 3, 4]))).status).toBe(422);
    expect((await sendPicture(new Uint8Array(SEND_LIMITS.imageBytes + 1))).status).toBe(413);
    const r = await sendPicture(png(40, 60));
    expect(r.status, await r.clone().text()).toBe(201);
    const [row] = await rows();
    expect((await call(`/media/${row.image}`)).status).toBe(404);
    const admin = await signIn();
    expect((await call(`/media/${row.image}`, { cookie: admin.cookie })).status).toBe(200);
    // Not part of a backup, and the daily clean-up leaves it while it waits.
    expect((await admin.api('GET', 'export')).media).toEqual([]);
    await maintain(testEnv, Date.now() + 3 * 86400_000);
    expect((await call(`/media/${row.image}`, { cookie: admin.cookie })).status).toBe(200);
  });
});

describe('deciding', () => {
  it('publishes what the admin made of it, under the rules of any item', async () => {
    const id = await sent(words({ type: 'dua', name: 'اسم' }));
    const admin = await signIn();
    const queue = await admin.api('GET', 'submissions');
    expect([queue.waiting, queue.submissions[0].name]).toEqual([1, 'اسم']);
    expect((await admin.api('GET', 'overview')).submissions).toBe(1);
    const item = { title: 'عنوان معدل', source: 'مصدر', body: [{ t: 'quote', text: 'نص معدل' }], religious: true };
    const refused = await admin.api('POST', `submissions/${id}/approve`, item, 422);
    expect(refused.missing).toEqual(['reviewedBy', 'review']);
    expect(await states(id)).toEqual([{ id, state: 'pending' }]);
    const { itemId } = await admin.api('POST', `submissions/${id}/approve`, { ...item, reviewedBy: 'مراجع', reviewConfirmed: true });
    const library = (await (await call('/v1/library')).json()) as any;
    expect(library.items.map((i: any) => [i.id, i.title])).toEqual([[itemId, 'عنوان معدل']]);
    expect((await admin.api('GET', `items/${itemId}`)).item.updatedBy).toBe('owner');
    expect(await states(id)).toEqual([{ id, state: 'approved', itemId }]);
    expect((await rows())[0]).toMatchObject({ title: '', body: '', source: '', name: '' });
    await admin.api('POST', `submissions/${id}/approve`, item, 409);
  });

  it('deletes what is rejected, its file too, and says why to the sender', async () => {
    const r = await sendPicture(png(30, 30, 7));
    const { id } = (await r.json()) as any;
    const [{ image }] = await rows();
    const admin = await signIn();
    await admin.api('POST', `submissions/${id}/reject`, { reason: 'because' }, 422);
    await admin.api('POST', `submissions/${id}/reject`, { reason: 'picture' });
    expect(await states(id)).toEqual([{ id, state: 'rejected', reason: 'picture' }]);
    expect((await rows())[0]).toMatchObject({ title: '', source: '', image: null });
    expect((await call(`/media/${image}`, { cookie: admin.cookie })).status).toBe(404);
    expect((await testEnv.MEDIA_KV.list()).keys).toEqual([]);
    await maintain(testEnv, Date.now() + 91 * 86400_000);
    expect(await rows()).toEqual([]);
  });

  it('acts on a report, hiding the item when asked', async () => {
    const admin = await signIn();
    const { item } = await admin.api('POST', 'items', {
      type: 'article', title: 'عنوان', religious: false, body: [{ t: 'p', text: 'نص' }],
    });
    await send({ schema: 1, kind: 'report', itemId: item.id, reason: 'other' }).then((r) => expect(r.status).toBe(404));
    await admin.api('POST', `items/${item.id}/state`, { state: 'published', baseUpdatedAt: item.updatedAt });
    const id = await sent({ schema: 1, kind: 'report', itemId: item.id, reason: 'offensive' });
    expect(await states(id)).toEqual([]);
    const [report] = (await admin.api('GET', 'submissions')).submissions;
    expect([report.kind, report.itemTitle, report.reason]).toEqual(['report', 'عنوان', 'offensive']);
    await admin.api('POST', `submissions/${id}/resolve`, { hide: true });
    expect((await call(`/v1/items/${item.id}`)).status).toBe(404);
  });
});
