import type { Admin, Env, Role } from './env';
import { ITERATIONS, ROUNDS } from './hasher';
import { HttpError, hex, json, now, randomHex, readJson, sha256 } from './http';
import { history } from './history';

const SESSION_DAYS = 14;
const WINDOW_MS = 15 * 60 * 1000;
export const LIMITS = { pair: 5, account: 20, ip: 20 };

const cookieName = '__Host-session';

function derive(env: Env, password: string, saltHex: string, iterations: number, rounds: number) {
  const salt = Uint8Array.from(saltHex.match(/../g)!, (h) => parseInt(h, 16));
  return env.HASHER.get(env.HASHER.idFromName('hasher')).derive(password, salt, iterations, rounds);
}

async function hashPassword(env: Env, password: string): Promise<string> {
  const salt = randomHex(16);
  return `pbkdf2-sha256$${ITERATIONS}$${ROUNDS}$${salt}$${await derive(env, password, salt, ITERATIONS, ROUNDS)}`;
}

function same(a: string, b: string): boolean {
  let diff = a.length ^ b.length;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i % b.length || 0);
  return diff === 0;
}

async function verifyPassword(env: Env, password: string, stored: string): Promise<boolean> {
  const [, iterations, rounds, salt, hash] = stored.split('$');
  return same(await derive(env, password, salt, Number(iterations), Number(rounds)), hash);
}

/** A key that only this server knows, to store addresses and names as unreadable tags. */
export async function tag(env: Env, value: string): Promise<string> {
  await env.DB.prepare("INSERT OR IGNORE INTO meta (k, v) VALUES ('tag_key', ?)").bind(randomHex(32)).run();
  const secret = await env.DB.prepare("SELECT v FROM meta WHERE k = 'tag_key'").first<string>('v');
  const key = await crypto.subtle.importKey(
    'raw',
    new TextEncoder().encode(secret!),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  return hex(await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(value)));
}

/** Counts this attempt first and only then decides, so that parallel tries cannot slip through. */
async function limit(env: Env, request: Request, account: string) {
  const ip = request.headers.get('CF-Connecting-IP') ?? 'local';
  const keys: [string, number][] = [
    [await tag(env, `ip:${ip}`), LIMITS.ip],
    [await tag(env, `account:${account}`), LIMITS.account],
    [await tag(env, `pair:${ip}|${account}`), LIMITS.pair],
  ];
  const time = Date.now();
  await env.DB.prepare('DELETE FROM attempts WHERE at < ?').bind(time - WINDOW_MS).run();
  await env.DB.batch(keys.map(([key]) => env.DB.prepare('INSERT INTO attempts VALUES (?, ?)').bind(key, time)));
  for (const [key, max] of keys) {
    const row = await env.DB.prepare('SELECT COUNT(*) AS n, MIN(at) AS first FROM attempts WHERE key = ?')
      .bind(key)
      .first<{ n: number; first: number }>();
    if (row!.n > max) {
      const retry = Math.max(1, Math.ceil((row!.first + WINDOW_MS - time) / 1000));
      throw new HttpError(429, 'too_many_attempts', { retryAfter: retry });
    }
  }
  // A success gives its own tries back, not those made from elsewhere.
  return () =>
    env.DB.prepare('DELETE FROM attempts WHERE key IN (?, ?) OR (key = ? AND at = ?)')
      .bind(keys[0][0], keys[2][0], keys[1][0], time)
      .run();
}

function username(value: unknown): string {
  if (typeof value !== 'string') throw new HttpError(422, 'bad_username');
  const name = value.trim().toLowerCase();
  if (!/^[\p{L}\p{N}._-]{3,32}$/u.test(name)) throw new HttpError(422, 'bad_username');
  return name;
}

function newPassword(value: unknown): string {
  if (typeof value !== 'string' || value.length < 10 || value.length > 200) {
    throw new HttpError(422, 'weak_password');
  }
  return value;
}

function cookie(value: string, maxAge: number): string {
  return `${cookieName}=${value}; Path=/; Max-Age=${maxAge}; HttpOnly; Secure; SameSite=Strict`;
}

function token(request: Request): string | null {
  const match = (request.headers.get('Cookie') ?? '').match(new RegExp(`(?:^|;\\s*)${cookieName}=([0-9a-f]{64})`));
  return match ? match[1] : null;
}

async function startSession(env: Env, admin: Admin): Promise<Response> {
  const value = randomHex(32);
  const age = SESSION_DAYS * 86400;
  await env.DB.batch([
    env.DB.prepare('DELETE FROM sessions WHERE expires_at < ?').bind(now()),
    env.DB.prepare('INSERT INTO sessions VALUES (?, ?, ?)').bind(
      await sha256(value),
      admin.id,
      new Date(Date.now() + age * 1000).toISOString(),
    ),
  ]);
  return json({ username: admin.username, role: admin.role }, 200, { 'Set-Cookie': cookie(value, age) });
}

export async function currentAdmin(env: Env, request: Request): Promise<Admin | null> {
  const value = token(request);
  if (!value) return null;
  return env.DB.prepare(
    'SELECT a.id, a.username, a.role FROM sessions s JOIN admins a ON a.id = s.admin_id WHERE s.token_hash = ? AND s.expires_at > ?',
  )
    .bind(await sha256(value), now())
    .first<Admin>();
}

/** SameSite=Strict already keeps the cookie at home; these two are the second and third lock. */
export function checkCsrf(request: Request) {
  if (request.method === 'GET' || request.method === 'HEAD') return;
  if (request.headers.get('Origin') !== new URL(request.url).origin) throw new HttpError(403, 'bad_origin');
  if (request.headers.get('X-Adhkari') !== '1') throw new HttpError(403, 'missing_header');
}

async function hasAdmin(env: Env) {
  return (await env.DB.prepare('SELECT 1 AS x FROM admins LIMIT 1').first()) !== null;
}

export async function status(env: Env, request: Request) {
  const admin = await currentAdmin(env, request);
  return json({ needsSetup: !(await hasAdmin(env)), username: admin?.username ?? null, ...(admin && { role: admin.role }) });
}

export async function setup(env: Env, request: Request) {
  const body = await readJson(request);
  if (await hasAdmin(env)) throw new HttpError(403, 'setup_done');
  await limit(env, request, 'setup');
  const secret = env.SETUP_TOKEN ?? '';
  if (secret.length < 16) throw new HttpError(503, 'setup_token_missing');
  const given = typeof body.token === 'string' ? body.token.trim() : '';
  if (!same(await sha256(given), await sha256(secret))) throw new HttpError(403, 'bad_setup_token');
  const used = await env.DB.prepare("SELECT v FROM meta WHERE k = 'used_setup'").first<string>('v');
  if (used === (await sha256(secret))) throw new HttpError(403, 'setup_token_used');
  const name = username(body.username);
  const hash = await hashPassword(env, newPassword(body.password));
  const inserted = await env.DB.prepare(
    'INSERT INTO admins (username, pass_hash, created_at) SELECT ?, ?, ? WHERE NOT EXISTS (SELECT 1 FROM admins) RETURNING id',
  )
    .bind(name, hash, now())
    .first<{ id: number }>();
  if (!inserted) throw new HttpError(403, 'setup_done');
  await env.DB.prepare("INSERT OR REPLACE INTO meta (k, v) VALUES ('used_setup', ?)").bind(await sha256(secret)).run();
  await history(env, name, 'admin_add', null, name);
  return startSession(env, { id: inserted.id, username: name, role: 'admin' });
}

export async function login(env: Env, request: Request) {
  const body = await readJson(request);
  const name = typeof body.username === 'string' ? body.username.trim().toLowerCase().slice(0, 64) : '';
  const password = typeof body.password === 'string' ? body.password.slice(0, 200) : '';
  const forgive = await limit(env, request, name);
  const row = await env.DB.prepare('SELECT id, username, role, pass_hash FROM admins WHERE username = ?')
    .bind(name)
    .first<Admin & { pass_hash: string }>();
  // An unknown name costs the same time as a wrong password.
  const stored = row?.pass_hash ?? `pbkdf2-sha256$${ITERATIONS}$${ROUNDS}$${'00'.repeat(16)}$${'00'.repeat(32)}`;
  const good = await verifyPassword(env, password, stored);
  if (!row || !good) throw new HttpError(401, 'bad_login');
  await forgive();
  return startSession(env, row);
}

export async function logout(env: Env, request: Request, everywhere: boolean, admin: Admin) {
  if (everywhere) {
    await env.DB.prepare('DELETE FROM sessions WHERE admin_id = ?').bind(admin.id).run();
  } else {
    await env.DB.prepare('DELETE FROM sessions WHERE token_hash = ?').bind(await sha256(token(request)!)).run();
  }
  return json({ ok: true }, 200, { 'Set-Cookie': cookie('', 0) });
}

async function confirmPassword(env: Env, request: Request, admin: Admin, value: unknown) {
  const forgive = await limit(env, request, admin.username);
  const stored = await env.DB.prepare('SELECT pass_hash FROM admins WHERE id = ?').bind(admin.id).first<string>('pass_hash');
  if (typeof value !== 'string' || !(await verifyPassword(env, value.slice(0, 200), stored!))) {
    throw new HttpError(403, 'bad_password');
  }
  await forgive();
}

export async function changePassword(env: Env, request: Request, admin: Admin) {
  const body = await readJson(request);
  const next = newPassword(body.next);
  await confirmPassword(env, request, admin, body.current);
  await env.DB.batch([
    env.DB.prepare('UPDATE admins SET pass_hash = ? WHERE id = ?').bind(await hashPassword(env, next), admin.id),
    env.DB.prepare('DELETE FROM sessions WHERE admin_id = ?').bind(admin.id),
  ]);
  await history(env, admin.username, 'password_change', null, '');
  return startSession(env, admin);
}

export async function listAdmins(env: Env) {
  const { results } = await env.DB.prepare('SELECT id, username, role, created_at AS createdAt FROM admins ORDER BY id').all();
  return json({ admins: results });
}

function roleOf(value: unknown): Role {
  if (value !== 'admin' && value !== 'reviewer') throw new HttpError(422, 'bad_role');
  return value;
}

export async function addAdmin(env: Env, request: Request, admin: Admin) {
  const body = await readJson(request);
  const name = username(body.username);
  const password = newPassword(body.password);
  const role = roleOf(body.role ?? 'admin');
  await confirmPassword(env, request, admin, body.current);
  const exists = await env.DB.prepare('SELECT 1 AS x FROM admins WHERE username = ?').bind(name).first();
  if (exists) throw new HttpError(409, 'username_taken');
  await env.DB.prepare('INSERT INTO admins (username, pass_hash, created_at, role) VALUES (?, ?, ?, ?)')
    .bind(name, await hashPassword(env, password), now(), role)
    .run();
  await history(env, admin.username, 'admin_add', null, name);
  return json({ ok: true }, 201);
}

/** Nobody changes their own role, so an admin always remains. */
export async function setRole(env: Env, request: Request, admin: Admin, id: number) {
  const body = await readJson(request);
  if (id === admin.id) throw new HttpError(409, 'cannot_change_self');
  const role = roleOf(body.role);
  await confirmPassword(env, request, admin, body.current);
  const row = await env.DB.prepare('UPDATE admins SET role = ? WHERE id = ? RETURNING username').bind(role, id).first<Admin>();
  if (!row) throw new HttpError(404, 'not_found');
  await history(env, admin.username, 'admin_role', null, row.username);
  return json({ ok: true });
}

export async function removeAdmin(env: Env, request: Request, admin: Admin, id: number) {
  const body = await readJson(request);
  if (id === admin.id) throw new HttpError(409, 'cannot_remove_self');
  await confirmPassword(env, request, admin, body.current);
  const row = await env.DB.prepare('DELETE FROM admins WHERE id = ? RETURNING username').bind(id).first<Admin>();
  if (!row) throw new HttpError(404, 'not_found');
  await env.DB.prepare('DELETE FROM sessions WHERE admin_id = ?').bind(id).run();
  await history(env, admin.username, 'admin_remove', null, row.username);
  return json({ ok: true });
}
