import { describe, expect, it } from 'vitest';
import { HASH_HERE_BYTES } from '../src/admin';
import { mediaStore } from '../src/media_store';
import { article, call, jpeg, png, publish, signIn, testEnv, webp } from './helpers';

const list = async (query = '') => (await call(`/v1/library${query}`)).json() as Promise<any>;

describe('the public API', () => {
  it('answers an empty library normally', async () => {
    expect(await list()).toEqual({ schema: 1, categories: [], items: [], next: null });
  });

  it('has the shape of the contract, and only published items', async () => {
    const c = await signIn();
    const category = (await c.api('POST', 'categories', { nameAr: 'قسم', nameEn: 'Section' })).id;
    await c.api('POST', 'categories', { nameAr: 'فارغ', nameEn: 'Empty' });
    const image = await c.upload(png(1080, 1920), 'image/png');
    const thumb = await c.upload(webp(270, 480), 'image/webp');
    const item = await publish(c, {
      type: 'image', category, title: 'صورة تجريبية', religious: false, image: image.name, thumb: thumb.name,
    });
    await c.api('POST', 'items', article({ category }));
    const data = await list();
    expect(data.categories).toEqual([{ id: category, nameAr: 'قسم', nameEn: 'Section', count: 1 }]);
    expect(data.items).toEqual([
      {
        id: item.id, type: 'image', category, title: 'صورة تجريبية', summary: '', source: '', sourceUrl: null,
        reviewedBy: '', pinned: false, publishedAt: item.publishedAt, updatedAt: item.updatedAt,
        image: {
          url: `https://library.test/media/${image.sha256}.png`, width: 1080, height: 1920,
          bytes: png(1080, 1920).length, sha256: image.sha256,
        },
        thumb: {
          url: `https://library.test/media/${thumb.sha256}.webp`, width: 270, height: 480,
          bytes: webp(270, 480).length, sha256: thumb.sha256,
        },
      },
    ]);
    const one = (await (await call(`/v1/items/${item.id}`)).json()) as any;
    expect(one).toEqual({ schema: 1, item: { ...data.items[0], body: [] } });
    const missing = await call('/v1/items/00000000-0000-0000-0000-000000000000');
    expect(missing.status).toBe(404);
    expect(await missing.json()).toEqual({ error: 'not_found' });
  });

  it('pages with a cursor, pinned first then newest', async () => {
    const c = await signIn();
    const made = [];
    for (let i = 0; i < 7; i++) made.push(await publish(c, article({ title: `عنصر ${i}` })));
    await c.api('POST', `items/${made[2].id}/pin`, { pinned: true, baseUpdatedAt: made[2].updatedAt });
    const titles: string[] = [];
    let cursor: string | null = '';
    let pages = 0;
    while (cursor !== null) {
      const data: any = await list(`?limit=3${cursor ? `&cursor=${cursor}` : ''}`);
      titles.push(...data.items.map((i: any) => i.title.slice(-1)));
      cursor = data.next;
      pages++;
    }
    expect(pages).toBe(3);
    expect(titles).toEqual(['2', '6', '5', '4', '3', '1', '0']);
    expect((await call('/v1/library?cursor=nonsense')).status).toBe(400);
    expect((await call('/v1/library?type=video')).status).toBe(400);
    expect((await list('?limit=500')).items.length).toBe(7);
    expect((await list('?type=image')).items).toEqual([]);
    expect((await list('?category=none')).items).toEqual([]);
  });

  it('gives a strong ETag, 304, and CORS for GET only', async () => {
    const c = await signIn();
    const item = await publish(c);
    for (const path of ['/v1/library', `/v1/items/${item.id}`]) {
      const first = await call(path);
      const etag = first.headers.get('ETag')!;
      expect(etag).toMatch(/^"[0-9a-f]{32}"$/);
      expect(first.headers.get('Cache-Control')).toBe('public, max-age=0, must-revalidate');
      expect(first.headers.get('Access-Control-Allow-Origin')).toBe('*');
      expect(first.headers.get('Set-Cookie')).toBeNull();
      for (const value of [etag, `W/${etag}`, `"other", ${etag}`]) {
        const again = await call(path, { headers: { 'If-None-Match': value } });
        expect(again.status).toBe(304);
        expect(again.headers.get('ETag')).toBe(etag);
      }
    }
    const before = (await call('/v1/library')).headers.get('ETag')!;
    await publish(c);
    expect((await call('/v1/library', { headers: { 'If-None-Match': before } })).status).toBe(200);
    const options = await call('/v1/library', { method: 'OPTIONS', csrf: false });
    expect(options.headers.get('Access-Control-Allow-Methods')).toBe('GET');
    expect((await call('/v1/library', { method: 'POST', body: {} })).status).toBe(405);
  });
});

describe('media', () => {
  it('reads type and size from the bytes', async () => {
    const c = await signIn();
    expect(await c.upload(jpeg(800, 600), 'image/jpeg')).toMatchObject({ width: 800, height: 600 });
    expect(await c.upload(webp(4096, 1), 'image/webp')).toMatchObject({ width: 4096, height: 1 });
    expect(await c.upload(png(5, 7), 'image/png')).toMatchObject({ width: 5, height: 7 });
  });

  it('refuses SVG, lies, metadata, animation and too much', async () => {
    const c = await signIn();
    const refused = async (bytes: Uint8Array, type: string, status = 422) => (await c.upload(bytes, type, status)).error;
    const svg = new TextEncoder().encode('<svg xmlns="http://www.w3.org/2000/svg" onload="alert(1)"></svg>');
    expect(await refused(svg, 'image/svg+xml')).toBe('unsupported_image');
    expect(await refused(svg, 'image/png')).toBe('unsupported_image');
    expect(await refused(png(5, 5), 'image/jpeg')).toBe('type_mismatch');
    expect(await refused(jpeg(5, 5, true), 'image/jpeg')).toBe('has_metadata');
    expect(await refused(png(5, 5, 0, 'eXIf'), 'image/png')).toBe('has_metadata');
    expect(await refused(png(5, 5, 0, 'acTL'), 'image/png')).toBe('animated');
    expect(await refused(png(4097, 5), 'image/png')).toBe('image_too_big');
    expect(await refused(png(0, 5), 'image/png')).toBe('image_too_big');
    expect(await refused(png(5, 5).subarray(0, 30), 'image/png')).toBe('bad_image');
    expect(await refused(new Uint8Array([...png(5, 5), 1, 2, 3]), 'image/png')).toBe('bad_image');
    expect(await refused(new Uint8Array(4 * 1024 * 1024 + 1), 'image/png', 413)).toBe('too_large');
    expect((await c.upload(png(5, 5), 'image/png', 422, '0'.repeat(64))).error).toBe('bad_hash');
    expect((await c.upload(png(5, 5), 'image/png', 422, 'x')).error).toBe('bad_hash');
    expect((await testEnv.MEDIA_KV.list()).keys).toEqual([]);
  });

  it('wants a thumbnail of at most 480 pixels', async () => {
    const c = await signIn();
    const wide = await c.upload(png(481, 481), 'image/png');
    const r = await c.api('POST', 'items', { type: 'image', image: wide.name, thumb: wide.name }, 422);
    expect(r.error).toBe('thumb_too_wide');
  });

  it('stops when the storage is full', async () => {
    const c = await signIn();
    const limit = testEnv.MAX_STORAGE_BYTES;
    testEnv.MAX_STORAGE_BYTES = '10';
    try {
      expect((await c.upload(png(5, 5), 'image/png', 507)).error).toBe('storage_full');
    } finally {
      testEnv.MAX_STORAGE_BYTES = limit;
    }
  });

  it('is public only while its item is published', async () => {
    const c = await signIn();
    const image = await c.upload(png(100, 100), 'image/png');
    const path = `/media/${image.name}`;
    expect((await call(path)).status).toBe(404);
    const draft = await call(path, { cookie: c.cookie });
    expect(draft.status).toBe(200);
    expect(draft.headers.get('Cache-Control')).toBe('private, no-store');
    const item = await publish(c, { type: 'image', title: 'ص', religious: false, image: image.name, thumb: image.name });
    const open = await call(path);
    expect(open.status).toBe(200);
    expect(open.headers.get('Content-Type')).toBe('image/png');
    expect(open.headers.get('X-Content-Type-Options')).toBe('nosniff');
    expect(open.headers.get('Cache-Control')).toBe('public, max-age=31536000, immutable');
    expect(new Uint8Array(await open.arrayBuffer())).toEqual(png(100, 100));
    expect((await call(path, { headers: { 'If-None-Match': open.headers.get('ETag')! } })).status).toBe(304);
    await c.api('POST', `items/${item.id}/state`, { state: 'hidden', baseUpdatedAt: item.updatedAt });
    expect((await call(path)).status).toBe(404);
    expect((await call('/media/..%2F..%2Fx')).status).toBe(404);
  });
});

describe('the media store', () => {
  it('keeps type and size beside the file, and writes a file once', async () => {
    const c = await signIn();
    const image = await c.upload(png(9, 9, 1), 'image/png');
    const stored = await testEnv.MEDIA_KV.getWithMetadata(image.name, 'arrayBuffer');
    expect(stored.metadata).toEqual({ type: 'image/png', size: png(9, 9, 1).length });
    await testEnv.MEDIA_KV.delete(image.name);
    await c.upload(png(9, 9, 1), 'image/png');
    expect(await testEnv.MEDIA_KV.get(image.name)).toBeNull();
  });

  it('checks the hash of a large file too', async () => {
    const c = await signIn();
    const large = webp(100, 100);
    const padded = new Uint8Array(HASH_HERE_BYTES + 100);
    padded.set(large);
    new DataView(padded.buffer).setUint32(4, padded.length - 8, true);
    new DataView(padded.buffer).setUint32(large.length + 4, padded.length - large.length - 8, true);
    expect((await c.upload(padded, 'image/webp', 422, '0'.repeat(64))).error).toBe('bad_hash');
    await c.upload(padded, 'image/webp');
  });

  it('serves a published file from the cache without reading the store again', async () => {
    const c = await signIn();
    const image = await c.upload(png(11, 11, 2), 'image/png');
    const item = await publish(c, { type: 'image', title: 'ص', religious: false, image: image.name, thumb: image.name });
    await (await call(`/media/${image.name}`)).arrayBuffer();
    await testEnv.MEDIA_KV.delete(image.name);
    const again = await call(`/media/${image.name}`);
    expect(new Uint8Array(await again.arrayBuffer())).toEqual(png(11, 11, 2));
    // The cache never overrules "hidden".
    await c.api('POST', `items/${item.id}/state`, { state: 'hidden', baseUpdatedAt: item.updatedAt });
    expect((await call(`/media/${image.name}`)).status).toBe(404);
  });

  it('uses R2 only when it is bound, and still finds files that are in KV', async () => {
    const bucket = (testEnv as unknown as { TEST_R2: R2Bucket }).TEST_R2;
    const bytes = png(3, 3);
    await mediaStore(testEnv).put('old', bytes as Uint8Array<ArrayBuffer>, 'image/png');
    const store = mediaStore({ ...testEnv, MEDIA_R2: bucket });
    await store.put('new', bytes as Uint8Array<ArrayBuffer>, 'image/png');
    expect(await testEnv.MEDIA_KV.get('new')).toBeNull();
    for (const name of ['old', 'new']) {
      const file = (await store.get(name))!;
      expect(new Uint8Array(await new Response(file.body).arrayBuffer())).toEqual(bytes);
    }
    await store.delete(['old', 'new']);
    expect([await store.get('old'), await store.get('new')]).toEqual([null, null]);
  });
});

describe('export and import', () => {
  it('exports in pages of a hundred', async () => {
    const c = await signIn();
    const insert = testEnv.DB.prepare(
      "INSERT INTO items (id, type, created_at, updated_at) VALUES (?, 'article', '2026-01-01', '2026-01-01')",
    );
    await testEnv.DB.batch(Array.from({ length: 101 }, (_, i) => insert.bind(`id-${String(i).padStart(3, '0')}`)));
    const first = await c.api('GET', 'export');
    const second = await c.api('GET', `export?page=${first.next}`);
    expect([first.items.length, second.items.length, second.next]).toEqual([100, 1, null]);
  });

  it('brings everything back, and does not publish what is not fit', async () => {
    const c = await signIn();
    const category = (await c.api('POST', 'categories', { nameAr: 'قسم', nameEn: 'Section' })).id;
    const image = await c.upload(png(10, 10), 'image/png');
    await publish(c, article({ category, religious: true, source: 'م', reviewedBy: 'ر', reviewConfirmed: true }));
    await publish(c, { type: 'image', title: 'ص', religious: false, image: image.name, thumb: image.name });
    const backup = await c.api('GET', 'export');
    expect(backup.media).toEqual([expect.objectContaining({ name: image.name, width: 10 })]);
    expect(JSON.stringify(backup)).not.toContain('pbkdf2');

    expect(await c.api('POST', 'import', backup)).toMatchObject({ added: 0, skipped: 2 });
    await testEnv.DB.batch([testEnv.DB.prepare('DELETE FROM items'), testEnv.DB.prepare('DELETE FROM categories')]);
    expect(await c.api('POST', 'import', backup)).toMatchObject({ added: 2, drafted: 0, errors: [] });
    const data = (await (await call('/v1/library')).json()) as any;
    expect(data.items.length).toBe(2);
    expect(data.categories[0].id).toBe(category);

    // A backup edited by hand cannot put unreviewed text in front of people.
    const religious = backup.items.find((i: any) => i.religious);
    religious.body[0].text = 'نص معدل';
    expect(await c.api('POST', 'import', { items: [religious], overwrite: true })).toMatchObject({ updated: 1, drafted: 1 });
    expect((await call(`/v1/items/${religious.id}`)).status).toBe(404);
    const bad = await c.api('POST', 'import', { items: [{ id: 'x' }, { ...religious, image: `${'0'.repeat(64)}.png` }], overwrite: true });
    expect(bad.errors.map((e: any) => e.error)).toEqual(['bad_id', 'unknown_media']);
  });
});
