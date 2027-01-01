import { describe, expect, it } from 'vitest';
import { PASSWORD, article, call, client, cookieOf, signIn } from './helpers';

async function reviewer() {
  const owner = await signIn();
  await owner.api('POST', 'admins', { username: 'checker', password: PASSWORD, current: PASSWORD, role: 'reviewer' });
  const r = await call('/admin/api/login', { method: 'POST', body: { username: 'checker', password: PASSWORD } });
  expect(((await r.json()) as any).role).toBe('reviewer');
  return { owner, checker: client(cookieOf(r)) };
}

describe('the reviewer role', () => {
  it('works on content and reads the review', async () => {
    const { checker } = await reviewer();
    await checker.api('POST', 'items', article());
    await checker.api('GET', 'items');
    await checker.api('GET', 'categories');
    await checker.api('GET', 'review?sheet=adhkar');
    const overview = await checker.api('GET', 'overview');
    expect(overview.recent).toBeNull();
    await checker.api('POST', 'logout', {});
  });

  it('has nothing of what belongs to admins', async () => {
    const { checker } = await reviewer();
    const no: [string, string, unknown?][] = [
      ['GET', 'stats'],
      ['GET', 'submissions'],
      ['POST', 'items/x/notify', {}],
      ['GET', 'history'],
      ['GET', 'admins'],
      ['POST', 'admins', {}],
      ['PUT', 'admins/1', { role: 'reviewer', current: PASSWORD }],
      ['DELETE', 'admins/1', { current: PASSWORD }],
      ['POST', 'password', { current: PASSWORD, next: 'another long password' }],
      ['POST', 'logout-all', {}],
      ['GET', 'export'],
      ['POST', 'import', {}],
      ['POST', 'review', {}],
      ['GET', 'review-export?sheet=adhkar'],
    ];
    for (const [method, path, body] of no) {
      expect((await checker.api(method, path, body, 403)).error, `${method} ${path}`).toBe('not_allowed');
    }
  });

  it('is changed by an admin, not by oneself, and counts at once', async () => {
    const { owner, checker } = await reviewer();
    const { admins } = await owner.api('GET', 'admins');
    const id = (name: string) => admins.find((a: any) => a.username === name).id;
    expect((await owner.api('PUT', `admins/${id('owner')}`, { role: 'reviewer', current: PASSWORD }, 409)).error).toBe('cannot_change_self');
    await owner.api('PUT', `admins/${id('checker')}`, { role: 'admin', current: PASSWORD });
    await checker.api('GET', 'stats');
  });
});
