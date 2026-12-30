import { createScheduledController } from 'cloudflare:test';
import { describe, expect, it } from 'vitest';
import { maintain } from '../src/admin';
import worker from '../src/index';
import { article, call, png, publish, signIn, testEnv, webp } from './helpers';

const DAY = 86400_000;

describe('publishing', () => {
  it('wants the source, the reviewer and the tick for religious text', async () => {
    const c = await signIn();
    // Nothing said about it: taken as religious.
    const { item } = await c.api('POST', 'items', article({ religious: undefined }));
    expect(item.religious).toBe(true);
    const refused = await c.api('POST', `items/${item.id}/state`, { state: 'published', baseUpdatedAt: item.updatedAt }, 422);
    expect(refused.missing).toEqual(['source', 'reviewedBy', 'review']);

    const input = article({ religious: true, source: 'مصدر تجريبي', reviewedBy: 'مراجع تجريبي' });
    let saved = (await c.api('PUT', `items/${item.id}`, { ...input, baseUpdatedAt: item.updatedAt })).item;
    const noTick = await c.api('POST', `items/${item.id}/state`, { state: 'published', baseUpdatedAt: saved.updatedAt }, 422);
    expect(noTick.missing).toEqual(['review']);

    saved = (await c.api('PUT', `items/${item.id}`, { ...input, reviewConfirmed: true, baseUpdatedAt: saved.updatedAt })).item;
    expect(saved.reviewConfirmed).toBe(true);
    const done = await c.api('POST', `items/${item.id}/state`, { state: 'published', baseUpdatedAt: saved.updatedAt });
    expect(done.item.state).toBe('published');
  });

  it('does not let reviewed text change without a new tick', async () => {
    const c = await signIn();
    const input = article({ religious: true, source: 'مصدر', reviewedBy: 'مراجع', reviewConfirmed: true });
    const item = await publish(c, input);
    const changed = { ...input, body: [{ t: 'p', text: 'نص آخر' }], baseUpdatedAt: item.updatedAt };
    const refused = await c.api('PUT', `items/${item.id}`, { ...changed, reviewConfirmed: false }, 422);
    expect(refused.missing).toEqual(['review']);
    await c.api('PUT', `items/${item.id}`, { ...changed, religious: true, source: '' }, 422);
    // Moving it to another category is not a change of the text.
    const { id } = await c.api('POST', 'categories', { nameAr: 'قسم', nameEn: 'Section' });
    const moved = await c.api('PUT', `items/${item.id}`, { ...input, reviewConfirmed: false, category: id, baseUpdatedAt: item.updatedAt });
    expect(moved.item.reviewConfirmed).toBe(true);
    const redone = await c.api('PUT', `items/${item.id}`, { ...changed, baseUpdatedAt: moved.item.updatedAt });
    expect(redone.item.body[0].text).toBe('نص آخر');
  });

  it('clears the tick of a draft when its text changes', async () => {
    const c = await signIn();
    const input = article({ religious: true, source: 'مصدر', reviewedBy: 'مراجع' });
    const { item } = await c.api('POST', 'items', { ...input, reviewConfirmed: true });
    const saved = await c.api('PUT', `items/${item.id}`, { ...input, title: 'جديد', baseUpdatedAt: item.updatedAt });
    expect(saved.item.reviewConfirmed).toBe(false);
  });

  it('treats the marks of Quran text as religious whatever the box says', async () => {
    const c = await signIn();
    const { item } = await c.api('POST', 'items', article({ body: [{ t: 'p', text: '\uFD3F \uFD3E' }] }));
    expect(item.religious).toBe(true);
  });

  it('keeps the text exactly as typed', async () => {
    const c = await signIn();
    const text = '  سطر\n\nسطر ثان  ';
    const { item } = await c.api('POST', 'items', article({ body: [{ t: 'quote', text, source: 'مصدر' }] }));
    expect(item.body).toEqual([{ t: 'quote', text, source: 'مصدر' }]);
  });

  it('wants a picture for a picture item and text for an article', async () => {
    const c = await signIn();
    const empty = await c.api('POST', 'items', article({ body: [{ t: 'p', text: '  ' }], title: '' }));
    const a = await c.api('POST', `items/${empty.item.id}/state`, { state: 'published', baseUpdatedAt: empty.item.updatedAt }, 422);
    expect(a.missing).toEqual(['title', 'body']);
    const image = await c.api('POST', 'items', { type: 'image', title: 'صورة', religious: false });
    const b = await c.api('POST', `items/${image.item.id}/state`, { state: 'published', baseUpdatedAt: image.item.updatedAt }, 422);
    expect(b.missing).toEqual(['image']);
  });

  it('checks sizes and shapes', async () => {
    const c = await signIn();
    const field = async (input: object) => (await c.api('POST', 'items', input, 422)).field;
    expect(await field(article({ title: 'ا'.repeat(121) }))).toBe('title');
    expect(await field(article({ summary: 'ا'.repeat(301) }))).toBe('summary');
    expect(await field(article({ body: [{ t: 'p', text: 'ا'.repeat(4001) }] }))).toBe('body');
    expect(await field(article({ body: Array(201).fill({ t: 'p', text: 'x' }) }))).toBe('body');
    expect(await field(article({ body: [{ t: 'script', text: 'x' }] }))).toBe('body');
    expect(await field(article({ sourceUrl: 'javascript:alert(1)' }))).toBe('sourceUrl');
    expect(await field(article({ image: '../secret' }))).toBe('image');
    expect(await field(article({ category: 'nope' }))).toBe('category');
    await c.api('POST', 'items', { type: 'video' }, 422);
  });
});

describe('editing', () => {
  it('warns when someone else saved first', async () => {
    const c = await signIn();
    const { item } = await c.api('POST', 'items', article());
    await c.api('PUT', `items/${item.id}`, article({ title: 'أول', baseUpdatedAt: item.updatedAt }));
    const conflict = await c.api('PUT', `items/${item.id}`, article({ title: 'ثان', baseUpdatedAt: item.updatedAt }), 409);
    expect(conflict.error).toBe('conflict');
    expect(conflict.item.title).toBe('أول');
  });

  it('keeps a trash: hidden from the public, restored as a draft, emptied after 30 days', async () => {
    const c = await signIn();
    const item = await publish(c);
    await c.api('DELETE', `items/${item.id}?forever=1`, undefined, 409);
    await c.api('DELETE', `items/${item.id}`);
    expect((await call(`/v1/items/${item.id}`)).status).toBe(404);
    expect((await c.api('GET', 'items')).total).toBe(0);
    expect((await c.api('GET', 'items?state=trash')).total).toBe(1);
    const restored = await c.api('POST', `items/${item.id}/restore`, {});
    expect(restored.item.state).toBe('draft');
    await c.api('DELETE', `items/${item.id}`);
    expect((await maintain(testEnv, Date.now() + 29 * DAY)).items).toBe(0);
    expect((await maintain(testEnv, Date.now() + 31 * DAY)).items).toBe(1);
    expect(await testEnv.DB.prepare('SELECT COUNT(*) AS n FROM items').first<number>('n')).toBe(0);
  });

  it('removes files that nothing uses any more', async () => {
    const c = await signIn();
    const image = await c.upload(png(1080, 1920), 'image/png');
    const thumb = await c.upload(webp(270, 480), 'image/webp');
    const unused = await c.upload(png(10, 10, 9), 'image/png');
    const item = await publish(c, { type: 'image', title: 'صورة', religious: false, image: image.name, thumb: thumb.name });
    await worker.scheduled(createScheduledController(), testEnv);
    expect(await testEnv.MEDIA_KV.get(unused.name)).not.toBeNull();
    await maintain(testEnv, Date.now() + 2 * DAY);
    expect(await testEnv.MEDIA_KV.get(unused.name)).toBeNull();
    expect(await testEnv.MEDIA_KV.get(image.name)).not.toBeNull();
    await c.api('DELETE', `items/${item.id}`);
    await c.api('DELETE', `items/${item.id}?forever=1`);
    expect(await testEnv.MEDIA_KV.get(image.name)).toBeNull();
    expect(await testEnv.MEDIA_KV.get(thumb.name)).toBeNull();
  });

  it('searches without minding harakat or the shape of alef, and filters', async () => {
    const c = await signIn();
    await c.api('POST', 'items', article({ title: 'أَمْثِلَة أولى' }));
    await c.api('POST', 'items', { type: 'image', title: '100% تجريبي', religious: false });
    const total = async (query: string) => (await c.api('GET', `items?${query}`)).total;
    expect(await total(`q=${encodeURIComponent('امثله')}`)).toBe(1);
    expect(await total(`q=${encodeURIComponent('%')}`)).toBe(1);
    expect(await total('type=image')).toBe(1);
    expect(await total('state=published')).toBe(0);
    expect(await total('category=-')).toBe(2);
    expect(await total(`q=${encodeURIComponent('x'.repeat(100))}`)).toBe(0);
  });

  it('orders, renames and deletes only empty categories', async () => {
    const c = await signIn();
    const a = (await c.api('POST', 'categories', { nameAr: 'أ', nameEn: 'Jumuah' })).id;
    const b = (await c.api('POST', 'categories', { nameAr: 'ب', nameEn: 'Jumuah' })).id;
    expect(a).toBe('jumuah');
    expect(b).not.toBe(a);
    await c.api('PUT', 'categories', { ids: [b, a] });
    await c.api('PUT', `categories/${a}`, { nameAr: 'اسم', nameEn: 'Name' });
    const { categories } = await c.api('GET', 'categories');
    expect(categories.map((x: any) => [x.id, x.nameEn])).toEqual([[b, 'Jumuah'], [a, 'Name']]);
    const { item } = await c.api('POST', 'items', article({ category: a }));
    await c.api('DELETE', `categories/${a}`, undefined, 409);
    await c.api('DELETE', `items/${item.id}`);
    await c.api('DELETE', `categories/${a}`);
    expect((await c.api('GET', `items/${item.id}`)).item.category).toBeNull();
  });

  it('keeps the history of who did what, the last 200', async () => {
    const c = await signIn();
    const item = await publish(c);
    await c.api('PUT', `items/${item.id}`, article({ title: 'ا', baseUpdatedAt: item.updatedAt }));
    const again = (await c.api('GET', `items/${item.id}`)).item;
    await c.api('PUT', `items/${item.id}`, article({ title: 'ب', baseUpdatedAt: again.updatedAt }));
    let { history } = await c.api('GET', 'history');
    expect(history.map((h: any) => h.action)).toEqual(['update', 'publish', 'create', 'admin_add']);
    expect(history[0]).toMatchObject({ admin: 'owner', title: 'ب', itemId: item.id });
    for (let i = 0; i < 205; i++) await c.api('PUT', 'categories', { ids: [] });
    ({ history } = await c.api('GET', 'history'));
    expect(history.length).toBe(200);
  });
});
