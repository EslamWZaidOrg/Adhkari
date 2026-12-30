import { env, exports } from 'cloudflare:workers';
import { expect } from 'vitest';
import type { Env } from '../src/env';
import { sha256 } from '../src/http';

export const testEnv = env as unknown as Env;
export const ORIGIN = 'https://library.test';
export const TOKEN = 'test-setup-token-0123456789';
export const PASSWORD = 'correct horse battery';
const worker = (exports as unknown as { default: Fetcher }).default;

export interface Options {
  method?: string;
  body?: unknown;
  headers?: Record<string, string>;
  cookie?: string;
  ip?: string;
  csrf?: boolean;
}

export function call(path: string, o: Options = {}): Promise<Response> {
  const method = o.method ?? 'GET';
  const headers: Record<string, string> = { 'CF-Connecting-IP': o.ip ?? '10.0.0.1' };
  if (method !== 'GET' && o.csrf !== false) {
    headers.Origin = ORIGIN;
    headers['X-Adhkari'] = '1';
  }
  if (o.cookie) headers.Cookie = o.cookie;
  let body: BodyInit | undefined;
  if (o.body instanceof Uint8Array) body = o.body as Uint8Array<ArrayBuffer>;
  else if (o.body !== undefined) {
    headers['Content-Type'] = 'application/json';
    body = JSON.stringify(o.body);
  }
  return worker.fetch(ORIGIN + path, { method, headers: { ...headers, ...o.headers }, body });
}

export const cookieOf = (r: Response) => r.headers.get('Set-Cookie')!.split(';')[0];

export interface Client {
  cookie: string;
  api<T = any>(method: string, path: string, body?: unknown, status?: number): Promise<T>;
  upload(bytes: Uint8Array, type: string, status?: number, hash?: string): Promise<any>;
}

export function client(cookie: string): Client {
  return {
    cookie,
    async api(method, path, body, status) {
      const r = await call(`/admin/api/${path}`, { method, body, cookie });
      const data = (await r.json()) as any;
      if (status === undefined) expect(r.status, JSON.stringify(data)).toBeLessThan(300);
      else expect(r.status, JSON.stringify(data)).toBe(status);
      return data;
    },
    async upload(bytes, type, status = 201, hash) {
      const sha = hash ?? (await sha256(bytes as Uint8Array<ArrayBuffer>));
      const headers = { 'Content-Type': type, 'X-Content-SHA256': sha };
      const r = await call('/admin/api/media', { method: 'POST', body: bytes, cookie, headers });
      const data = (await r.json()) as any;
      expect(r.status, JSON.stringify(data)).toBe(status);
      return data;
    },
  };
}

export async function signIn(): Promise<Client> {
  const r = await call('/admin/api/setup', { method: 'POST', body: { token: TOKEN, username: 'owner', password: PASSWORD } });
  expect(r.status).toBe(200);
  return client(cookieOf(r));
}

const bytes = (...parts: (number[] | Uint8Array | string)[]) =>
  new Uint8Array(parts.flatMap((p) => (typeof p === 'string' ? [...p].map((c) => c.charCodeAt(0)) : [...p])));
const be32 = (n: number) => [(n >>> 24) & 255, (n >>> 16) & 255, (n >>> 8) & 255, n & 255];
const le32 = (n: number) => be32(n).reverse();
const be16 = (n: number) => [n >> 8, n & 255];

const chunk = (type: string, data: number[]) => bytes(be32(data.length), type, data, [0, 0, 0, 0]);

/** Just enough of each format for the checks; `seed` makes different files. */
export function png(width: number, height: number, seed = 0, extra?: string): Uint8Array {
  return bytes(
    [0x89], 'PNG\r\n', [0x1a, 0x0a],
    chunk('IHDR', [...be32(width), ...be32(height), 8, 2, 0, 0, 0]),
    ...(extra ? [chunk(extra, [1, 2, 3, 4])] : []),
    chunk('IDAT', [seed & 255, seed >> 8]),
    chunk('IEND', []),
  );
}

export function jpeg(width: number, height: number, exif = false): Uint8Array {
  return bytes(
    [0xff, 0xd8],
    exif ? bytes([0xff, 0xe1], be16(8), 'Exif', [0, 0]) : bytes([0xff, 0xe0], be16(7), 'JFIF', [0]),
    [0xff, 0xc0], be16(11), [8], be16(height), be16(width), [1, 1, 0x11, 0],
    [0xff, 0xda], be16(8), [1, 1, 0, 0, 63, 0], [0x12, 0x34, 0xff, 0xd9],
  );
}

export function webp(width: number, height: number): Uint8Array {
  const bits = ((width - 1) | ((height - 1) << 14)) >>> 0;
  const vp8l = bytes('VP8L', le32(9), [0x2f], le32(bits), [0, 0, 0, 0], [0]);
  return bytes('RIFF', le32(4 + vp8l.length), 'WEBP', vp8l);
}

/** Neutral placeholders only: no religious text belongs in a test. */
export const article = (extra: Record<string, unknown> = {}) => ({
  type: 'article',
  title: 'عنوان تجريبي',
  summary: 'ملخص تجريبي',
  religious: false,
  body: [{ t: 'p', text: 'نص تجريبي' }],
  ...extra,
});

export async function publish(c: Client, input: Record<string, unknown> = article()) {
  const { item } = await c.api('POST', 'items', input);
  const done = await c.api('POST', `items/${item.id}/state`, { state: 'published', baseUpdatedAt: item.updatedAt });
  return done.item;
}
