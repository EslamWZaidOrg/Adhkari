import { describe, expect, it } from 'vitest';
import content from '../../content/adhkar.json';
import reciters from '../src/reciters.json';
import readings from '../../content/raw/mp3quran/readings.json';
import { maintain } from '../src/admin';
import { recitersOf } from '../scripts/texts.mjs';
import { article, call, png, publish, signIn, testEnv, type Client } from './helpers';

const dhikr = content.adhkar[0].id;
const other = content.adhkar[1].id;

const share = (shares: Record<string, number>) =>
  call('/v1/count', { method: 'POST', body: { schema: 1, install: false, open: false, shares }, csrf: false });
const popular = async () => (await (await call('/v1/popular')).json()) as any;

describe('the most shared', () => {
  it('stays as it was until the owner changes something', async () => {
    await share({ [dhikr]: 4 });
    expect(await popular()).toEqual({ schema: 1, items: [{ id: dhikr, count: 4 }] });
  });

  it('takes the pins, the hidden and the title of the owner', async () => {
    const admin = await signIn();
    const item = await publish(admin, article({ title: 'from the library' }));
    await share({ [dhikr]: 4, [other]: 9 });
    const pin = `lib:${item.id}`;
    await admin.api('PUT', 'popular', { titleAr: 'عنوان', titleEn: '', pinned: [pin, dhikr], hidden: [other] });
    expect(await popular()).toEqual({
      schema: 1,
      items: [{ id: dhikr, count: 4 }],
      pinned: [{ id: pin, title: 'from the library' }, { id: dhikr }],
      title: { ar: 'عنوان' },
    });
    const view = await admin.api('GET', 'popular');
    expect(view.pinned.map((p: any) => [p.id, p.count])).toEqual([[pin, 0], [dhikr, 4]]);
    expect(view.counted.map((p: any) => p.id)).toContain(other);
    await admin.api('POST', `items/${item.id}/state`, { state: 'hidden', baseUpdatedAt: (await admin.api('GET', `items/${item.id}`)).item.updatedAt });
    expect((await popular()).pinned).toEqual([{ id: dhikr }]);
    const found = await admin.api('GET', `popular/choices?q=${dhikr}`);
    expect(found.choices.map((c: any) => c.id)).toContain(dhikr);
  });

  it('takes only what exists', async () => {
    const admin = await signIn();
    const put = (pinned: string[], hidden: string[] = [], titleAr = '') =>
      admin.api('PUT', 'popular', { titleAr, titleEn: '', pinned, hidden }, 422);
    await put(['not-a-dhikr']);
    await put([dhikr], [dhikr]);
    await put([], [], 'x'.repeat(41));
  });
});

const give = async (admin: Client, id: number, source = 'مصدر تجريبي') => {
  const { name } = await admin.upload(png(256, 256, id), 'image/png');
  await admin.api('PUT', `reciters/${id}`, { image: name, source });
  return name as string;
};

describe('reciter pictures', () => {
  const doc = async () => (await (await call('/v1/app')).json()) as any;

  it('are named like the catalog of the app', () => {
    expect(reciters).toEqual(recitersOf(readings));
  });

  it('need a source, are public, and are kept by the clean-up', async () => {
    const admin = await signIn();
    expect((await doc()).reciters).toBeUndefined();
    const { name } = await admin.upload(png(256, 256), 'image/png');
    expect((await call(`/media/${name}`)).status).toBe(404);
    await admin.api('PUT', 'reciters/1', { image: name, source: ' ' }, 422);
    await admin.api('PUT', 'reciters/999999', { image: name, source: 's' }, 404);
    await admin.api('PUT', 'reciters/1', { image: name, source: 'إذن تجريبي' });
    expect((await doc()).reciters).toEqual({ 1: `https://library.test/media/${name}` });
    await maintain(testEnv, Date.now() + 3 * 86400_000);
    expect((await call(`/media/${name}`)).status).toBe(200);
    expect((await admin.api('GET', 'reciters')).reciters.find((r: any) => r.id === 1).source).toBe('إذن تجريبي');
    await admin.api('DELETE', 'reciters/1');
    expect((await call(`/media/${name}`)).status).toBe(404);
    expect((await testEnv.MEDIA_KV.list()).keys).toEqual([]);
  });

  it('refuses a large picture, and comes back from a backup', async () => {
    const admin = await signIn();
    const { name } = await admin.upload(png(900, 900), 'image/png');
    await admin.api('PUT', 'reciters/1', { image: name, source: 's' }, 422);
    await give(admin, 10);
    const backup = await admin.api('GET', 'export');
    expect(Object.keys(backup.app.reciters)).toEqual(['10']);
    await testEnv.DB.prepare("DELETE FROM meta WHERE k = 'reciter_pictures'").run();
    await admin.api('POST', 'import', { categories: [], items: [], app: backup.app });
    expect(Object.keys((await doc()).reciters)).toEqual(['10']);
  });
});
