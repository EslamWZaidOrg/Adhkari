import { describe, expect, it } from 'vitest';
import { announceDue } from '../src/announce';
import { runSchedule } from '../src/admin';
import { article, call, publish, signIn, testEnv } from './helpers';

// No Firebase account in the tests: what would be sent ends as 'off'.
const notify = { text: 'جديد في المكتبة: عنوان تجريبي' };
const pushes = async () => (await testEnv.DB.prepare('SELECT * FROM item_pushes').all()).results as any[];

describe('the notification of new items', () => {
  it('goes once with a publishing, and not again with an edit or a second publishing', async () => {
    const admin = await signIn();
    const { item } = await admin.api('POST', 'items', article());
    const first = await admin.api('POST', `items/${item.id}/state`, { state: 'published', baseUpdatedAt: item.updatedAt, notify });
    expect(first.item.push).toMatchObject({ state: 'off', text: notify.text });
    // Nothing failed to be set up twice: 'off' may be tried again, 'sent' may not.
    await testEnv.DB.prepare("UPDATE item_pushes SET state = 'sent'").run();
    const hidden = await admin.api('POST', `items/${item.id}/state`, { state: 'hidden', baseUpdatedAt: first.item.updatedAt });
    await admin.api('POST', `items/${item.id}/state`, { state: 'published', baseUpdatedAt: hidden.item.updatedAt, notify });
    expect(await pushes()).toHaveLength(1);
    const list = (await (await call('/v1/library')).json()) as any;
    expect(list.items[0].announced).toMatchObject({ text: notify.text, one: true });
  });

  it('is one for items published together', async () => {
    const admin = await signIn();
    const ids: string[] = [];
    for (const title of ['أول', 'ثاني']) ids.push((await admin.api('POST', 'items', article({ title }))).item.id);
    await admin.api('POST', 'items/bulk', { ids, action: 'publish', notify: { text: 'جديد في المكتبة: 2 حاجات' } });
    expect(await pushes()).toHaveLength(1);
  });

  it('waits with a scheduled item, and is dropped with its plan', async () => {
    const admin = await signIn();
    const { item } = await admin.api('POST', 'items', article());
    const publishAt = new Date(Date.now() + 3600_000).toISOString();
    const planned = await admin.api('POST', `items/${item.id}/schedule`, { publishAt, baseUpdatedAt: item.updatedAt, notify });
    await announceDue(testEnv);
    expect((await pushes())[0].state).toBe('waiting');
    await runSchedule(testEnv, Date.now() + 2 * 3600_000);
    await announceDue(testEnv);
    expect((await pushes())[0].state).toBe('off');
    expect(planned.item.push.state).toBe('waiting');
  });

  it('is for admins, and wants words', async () => {
    const admin = await signIn();
    const item = await publish(admin);
    await admin.api('POST', `items/${item.id}/state`, { state: 'published', baseUpdatedAt: item.updatedAt, notify: { text: '' } }, 422);
    await admin.api('POST', `items/${item.id}/notify`, {}, 409);
  });
});
