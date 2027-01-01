// Firebase Cloud Messaging, to topics only: this server never sees, asks for or keeps the number
// of any phone. The service account is the Worker secret FCM_SERVICE_ACCOUNT; without it nothing
// is sent and the app shows the card as before.
import type { Env } from './env';

interface Account {
  project_id: string;
  client_email: string;
  private_key: string;
}

const TOKEN_URL = 'https://oauth2.googleapis.com/token';
/** The Firebase project of the app. A key of any other reaches no phone of it. */
export const PROJECT_ID = 'adhkari-544f1';
const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';
/** The channel of the app that news arrive on (reminder_service.dart). */
const CHANNEL = 'library_news_v2';

/** What is wrong with the secret, before Google is asked anything. */
export type KeyProblem = 'missing' | 'not_json' | 'not_a_key' | 'wrong_project';

export function readKey(env: Env): { account: Account } | { problem: KeyProblem; project?: string } {
  const text = (env.FCM_SERVICE_ACCOUNT ?? '').trim();
  if (!text) return { problem: 'missing' };
  let value: Account;
  try {
    value = JSON.parse(text) as Account;
  } catch {
    return { problem: 'not_json' };
  }
  const ok =
    /^[a-z0-9-]{4,40}$/.test(value?.project_id) &&
    typeof value.client_email === 'string' && value.client_email.includes('@') &&
    typeof value.private_key === 'string' && value.private_key.includes('PRIVATE KEY');
  if (!ok) return { problem: 'not_a_key' };
  if (value.project_id !== PROJECT_ID) return { problem: 'wrong_project', project: value.project_id };
  return { account: value };
}

export function account(env: Env): Account | null {
  const key = readKey(env);
  return 'account' in key ? key.account : null;
}

const base64url = (data: Uint8Array | string) =>
  btoa(String.fromCharCode(...(typeof data === 'string' ? new TextEncoder().encode(data) : data)))
    .replace(/=+$/, '').replace(/\+/g, '-').replace(/\//g, '_');

/** A signed request for an access token, as Google's service accounts do it. */
export async function assertion(a: Account, at: number): Promise<string> {
  const der = Uint8Array.from(atob(a.private_key.replace(/-----[^-]+-----|\s/g, '')), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey('pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  const iat = Math.floor(at / 1000);
  const claims = { iss: a.client_email, scope: SCOPE, aud: TOKEN_URL, iat, exp: iat + 3600 };
  const input = `${base64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }))}.${base64url(JSON.stringify(claims))}`;
  const signature = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(input));
  return `${input}.${base64url(new Uint8Array(signature))}`;
}

/** Kept in memory only, never stored or logged. */
let cached: { of: string; token: string; until: number } | null = null;

export const forgetToken = () => (cached = null);

/** An error whose words may be shown and stored: a status of Google, never a secret. */
export class PushError extends Error {}

async function reason(response: Response): Promise<string> {
  const data = (await response.json().catch(() => null)) as { error?: string | { status?: string } } | null;
  const code = typeof data?.error === 'string' ? data.error : data?.error?.status;
  return `${response.status}${code && /^[A-Za-z_]{1,60}$/.test(code) ? ` ${code}` : ''}`;
}

export async function accessToken(a: Account, at: number): Promise<string> {
  const of = `${a.client_email} ${a.private_key.length}`;
  if (cached?.of === of && at < cached.until) return cached.token;
  let jwt: string;
  try {
    jwt = await assertion(a, at);
  } catch {
    throw new PushError('bad_key');
  }
  const response = await fetch(TOKEN_URL, {
    method: 'POST',
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: jwt }),
  });
  if (!response.ok) throw new PushError(`auth ${await reason(response)}`);
  const data = (await response.json()) as { access_token?: string; expires_in?: number };
  if (!data.access_token) throw new PushError('auth no_token');
  cached = { of, token: data.access_token, until: at + Math.max(0, (data.expires_in ?? 0) - 300) * 1000 };
  return data.access_token;
}

export interface Push {
  condition: string;
  title: string;
  body: string;
  /** Lets a second copy replace the first. */
  id: string;
  /** "screen:qibla", "item:<id>", "store:" or "". */
  action: string;
  /** Not delivered after this moment. */
  until: number;
}

export function fcmMessage(p: Push, at: number) {
  const ttl = Math.max(60, Math.min(2 * 86400, Math.floor((p.until - at) / 1000)));
  return {
    message: {
      condition: p.condition,
      notification: { title: p.title, body: p.body },
      data: { id: p.id, action: p.action },
      android: { ttl: `${ttl}s`, priority: 'HIGH', notification: { channel_id: CHANNEL, tag: p.id } },
      apns: {
        headers: { 'apns-expiration': String(Math.floor(at / 1000) + ttl), 'apns-collapse-id': p.id },
        payload: { aps: { sound: 'default' } },
      },
    },
  };
}

/** Google checks the message and the right to send it, and sends nothing. */
export async function validate(a: Account, at = Date.now()): Promise<void> {
  const token = await accessToken(a, at);
  const response = await fetch(`https://fcm.googleapis.com/v1/projects/${a.project_id}/messages:send`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    // The topic of the test phones, though nothing is delivered anyway.
    body: JSON.stringify({ validate_only: true, message: { topic: 'test', data: { id: 'check' } } }),
  });
  if (!response.ok) {
    if (response.status === 401) forgetToken();
    throw new PushError(`fcm ${await reason(response)}`);
  }
}

/** Resolves once Google accepted it, which is not the same as a phone having shown it. */
export async function send(a: Account, p: Push, at = Date.now()): Promise<void> {
  const token = await accessToken(a, at);
  const response = await fetch(`https://fcm.googleapis.com/v1/projects/${a.project_id}/messages:send`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify(fcmMessage(p, at)),
  });
  if (!response.ok) {
    if (response.status === 401) forgetToken();
    throw new PushError(`fcm ${await reason(response)}`);
  }
}
