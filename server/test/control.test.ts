import { describe, expect, it } from 'vitest';
import { runSchedule } from '../src/admin';
import { article, call, publish, signIn, testEnv } from './helpers';

const titles = async (query = '') =>
  ((await (await call(`/v1/library${query}`)).json()) as any).items.map((i: any) => i.title);

describe('the order of the list', () => {
  it('is newest first until an admin moves an item, across pages too', async () => {
    const admin = await signIn();
    const ids: Record<string, string> = {};
    for (const title of ['a', 'b', 'c']) {
      ids[title] = (await publish(admin, article({ title }))).id;
      await new Promise((r) => setTimeout(r, 3));
    }
    expect(await titles()).toEqual(['c', 'b', 'a']);
    await admin.api('POST', `items/${ids.a}/move`, { direction: 'up' });
    expect(await titles()).toEqual(['c', 'a', 'b']);
    await admin.api('POST', `items/${ids.c}/move`, { direction: 'down' });
    expect(await titles()).toEqual(['a', 'c', 'b']);
    await admin.api('POST', `items/${ids.b}/move`, { direction: 'top' });
    expect(await titles()).toEqual(['b', 'a', 'c']);
    const first = (await (await call('/v1/library?limit=2')).json()) as any;
    expect(await titles(`?limit=2&cursor=${first.next}`)).toEqual(['c']);
  });

  it('searches titles and summaries', async () => {
    const admin = await signIn();
    await publish(admin, article({ title: 'alpha' }));
    await publish(admin, article({ title: 'beta', summary: 'gamma' }));
    expect(await titles('?q=ALPH')).toEqual(['alpha']);
    expect(await titles('?q=gamma')).toEqual(['beta']);
    expect(await titles('?q=%25')).toEqual([]);
  });
});

describe('a planned item', () => {
  it('publishes itself at its time, only while it may still be published', async () => {
    const admin = await signIn();
    const { item } = await admin.api('POST', 'items', article({ title: 'later' }));
    const plan = (publishAt: string | null, base: string, status?: number) =>
      admin.api('POST', `items/${item.id}/schedule`, { publishAt, baseUpdatedAt: base }, status);
    await plan(new Date(Date.now() - 1000).toISOString(), item.updatedAt, 422);
    const at = Date.now() + 3600_000;
    const planned = await plan(new Date(at).toISOString(), item.updatedAt);
    expect(planned.item.publishAt).toBe(new Date(at).toISOString());
    await runSchedule(testEnv, at - 1000);
    expect(await titles()).toEqual([]);
    await runSchedule(testEnv, at + 1000);
    expect(await titles()).toEqual(['later']);

    // Text that was changed after the plan needs its tick again.
    const other = (await admin.api('POST', 'items', { ...article(), religious: true, source: 's', reviewedBy: 'r', reviewConfirmed: true })).item;
    const set = await admin.api('POST', `items/${other.id}/schedule`, { publishAt: new Date(at).toISOString(), baseUpdatedAt: other.updatedAt });
    await admin.api('PUT', `items/${other.id}`, { ...article(), religious: true, source: 's2', reviewedBy: 'r', baseUpdatedAt: set.item.updatedAt });
    await runSchedule(testEnv, at + 1000);
    const left = (await admin.api('GET', `items/${other.id}`)).item;
    expect([left.state, left.publishAt]).toEqual(['draft', null]);
  });
});

describe('many at once', () => {
  it('keeps every rule of publishing one', async () => {
    const admin = await signIn();
    const good = (await admin.api('POST', 'items', article({ title: 'good' }))).item.id;
    const bare = (await admin.api('POST', 'items', { type: 'article', title: 'bare', body: [{ t: 'p', text: 'x' }] })).item.id;
    const done = await admin.api('POST', 'items/bulk', { ids: [good, bare], action: 'publish' });
    expect([done.done, done.failed[0].id]).toEqual([1, bare]);
    expect(done.failed[0].missing).toContain('source');
    await admin.api('POST', 'items/bulk', { ids: [good], action: 'pin' });
    expect((await admin.api('GET', `items/${good}`)).item.pinned).toBe(true);
    await admin.api('POST', 'items/bulk', { ids: [good, bare], action: 'hide' });
    expect(await titles()).toEqual([]);
    await admin.api('POST', 'items/bulk', { ids: [good], action: 'delete' }, 422);
    await admin.api('POST', 'items/bulk', { ids: [good, bare], action: 'trash' });
    expect((await admin.api('GET', 'items?state=trash')).total).toBe(2);
  });
});
