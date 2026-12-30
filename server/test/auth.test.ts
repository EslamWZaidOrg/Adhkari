import { describe, expect, it } from 'vitest';
import { LIMITS } from '../src/auth';
import { call, client, cookieOf, PASSWORD, signIn, testEnv, TOKEN } from './helpers';

const post = (path: string, body: unknown, extra = {}) => call(`/admin/api/${path}`, { method: 'POST', body, ...extra });
const login = (password: string, extra = {}, username = 'owner') => post('login', { username, password }, extra);
const code = async (r: Response) => ((await r.json()) as { error: string }).error;

describe('setup', () => {
  it('needs the token, works once, and the token is dead afterwards', async () => {
    let status = await (await call('/admin/api/status')).json();
    expect(status).toEqual({ needsSetup: true, username: null });
    const wrong = await post('setup', { token: 'x'.repeat(30), username: 'owner', password: PASSWORD });
    expect(wrong.status).toBe(403);
    await signIn();
    status = await (await call('/admin/api/status')).json();
    expect(status).toEqual({ needsSetup: false, username: null });
    const again = await post('setup', { token: TOKEN, username: 'other', password: PASSWORD });
    expect(await code(again)).toBe('setup_done');
    // Even with every admin removed by hand, the same token does not work a second time.
    await testEnv.DB.prepare('DELETE FROM admins').run();
    const reused = await post('setup', { token: TOKEN, username: 'owner', password: PASSWORD });
    expect(await code(reused)).toBe('setup_token_used');
  });

  it('refuses a short password', async () => {
    const r = await post('setup', { token: TOKEN, username: 'owner', password: 'short' });
    expect(await code(r)).toBe('weak_password');
  });
});

describe('sessions', () => {
  it('sets a strict cookie, stores only hashes, and signs out', async () => {
    await signIn();
    const r = await login(PASSWORD);
    const header = r.headers.get('Set-Cookie')!;
    for (const part of ['__Host-session=', 'HttpOnly', 'Secure', 'SameSite=Strict', 'Path=/', `Max-Age=${14 * 86400}`]) {
      expect(header).toContain(part);
    }
    const cookie = cookieOf(r);
    const { results } = await testEnv.DB.prepare('SELECT token_hash FROM sessions').all();
    expect(JSON.stringify(results)).not.toContain(cookie.split('=')[1]);
    const stored = await testEnv.DB.prepare('SELECT pass_hash FROM admins').first<string>('pass_hash');
    expect(stored).toMatch(/^pbkdf2-sha256\$100000\$6\$[0-9a-f]{32}\$[0-9a-f]{64}$/);
    expect((await call('/admin/api/overview', { cookie })).status).toBe(200);
    await post('logout', {}, { cookie });
    expect((await call('/admin/api/overview', { cookie })).status).toBe(401);
  });

  it('ends expired sessions', async () => {
    const c = await signIn();
    await testEnv.DB.prepare('UPDATE sessions SET expires_at = ?').bind('2000-01-01T00:00:00.000Z').run();
    await c.api('GET', 'overview', undefined, 401);
  });

  it('signs out everywhere', async () => {
    const first = await signIn();
    const second = client(cookieOf(await login(PASSWORD)));
    await second.api('POST', 'logout-all', {});
    await first.api('GET', 'overview', undefined, 401);
    await second.api('GET', 'overview', undefined, 401);
  });

  it('changes the password and drops the other sessions', async () => {
    const first = await signIn();
    const r = await post('password', { current: PASSWORD, next: 'another long one' }, { cookie: first.cookie });
    expect(r.status).toBe(200);
    await first.api('GET', 'overview', undefined, 401);
    expect((await call('/admin/api/overview', { cookie: cookieOf(r) })).status).toBe(200);
    expect((await login(PASSWORD)).status).toBe(401);
    expect((await login('another long one')).status).toBe(200);
  });

  it('adds and removes admins only with the password', async () => {
    const c = await signIn();
    await c.api('POST', 'admins', { username: 'second', password: PASSWORD, current: 'no' }, 403);
    await c.api('POST', 'admins', { username: 'second', password: PASSWORD, current: PASSWORD });
    const { admins } = await c.api('GET', 'admins');
    expect(admins.map((a: any) => a.username)).toEqual(['owner', 'second']);
    await c.api('DELETE', `admins/${admins[0].id}`, { current: PASSWORD }, 409);
    const other = client(cookieOf(await login(PASSWORD, {}, 'second')));
    await c.api('DELETE', `admins/${admins[1].id}`, { current: PASSWORD });
    await other.api('GET', 'overview', undefined, 401);
  });

  it('refuses every admin call without a session', async () => {
    for (const path of ['overview', 'items', 'categories', 'history', 'export', 'admins']) {
      expect((await call(`/admin/api/${path}`)).status).toBe(401);
    }
    expect((await post('media', {})).status).toBe(401);
    expect((await post('import', {})).status).toBe(401);
  });
});

describe('limits', () => {
  it('stops guessing from one address, without stopping the owner elsewhere', async () => {
    await signIn();
    for (let i = 0; i < LIMITS.pair; i++) expect((await login('wrong password!')).status).toBe(401);
    const blocked = await login(PASSWORD);
    expect(blocked.status).toBe(429);
    expect(Number(blocked.headers.get('Retry-After'))).toBeGreaterThan(800);
    expect((await login(PASSWORD, { ip: '10.0.0.2' })).status).toBe(200);
  });

  it('stops guessing one account from many addresses', async () => {
    await signIn();
    for (let i = 0; i < LIMITS.account; i++) await login('wrong password!', { ip: `10.1.0.${i}` });
    expect((await login(PASSWORD, { ip: '10.2.0.1' })).status).toBe(429);
  });

  it('counts an address across names, and keeps no plain address or name', async () => {
    await signIn();
    for (let i = 0; i < LIMITS.ip; i++) await login('wrong password!', { ip: '192.0.2.7' }, `name${i}`);
    expect((await login(PASSWORD, { ip: '192.0.2.7' })).status).toBe(429);
    const { results } = await testEnv.DB.prepare('SELECT key FROM attempts').all();
    expect(JSON.stringify(results)).not.toMatch(/192\.0|owner|name1/);
    await testEnv.DB.prepare('UPDATE attempts SET at = at - ?').bind(16 * 60 * 1000).run();
    expect((await login(PASSWORD, { ip: '192.0.2.7' })).status).toBe(200);
  });
});

describe('CSRF and headers', () => {
  it('wants the same origin and the custom header on every change', async () => {
    const c = await signIn();
    const body = { nameAr: 'قسم', nameEn: 'Section' };
    const base = { method: 'POST', body, cookie: c.cookie };
    expect((await call('/admin/api/categories', { ...base, csrf: false })).status).toBe(403);
    const foreign = await call('/admin/api/categories', { ...base, headers: { Origin: 'https://evil.test' } });
    expect(await code(foreign)).toBe('bad_origin');
    const noHeader = await call('/admin/api/categories', { ...base, headers: { 'X-Adhkari': '' } });
    expect(await code(noHeader)).toBe('missing_header');
    const form = await call('/admin/api/categories', { ...base, headers: { 'Content-Type': 'text/plain' } });
    expect(form.status).toBe(415);
  });

  it('answers the admin API without caching, sniffing or CORS', async () => {
    const c = await signIn();
    const r = await call('/admin/api/overview', { cookie: c.cookie });
    expect(r.headers.get('Cache-Control')).toBe('no-store');
    expect(r.headers.get('X-Content-Type-Options')).toBe('nosniff');
    expect(r.headers.get('X-Robots-Tag')).toContain('noindex');
    expect(r.headers.get('Access-Control-Allow-Origin')).toBeNull();
  });
});
