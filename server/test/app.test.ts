import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { appDocument, isQuiet, pushDue, targets } from '../src/app';
import { assertion, forgetToken } from '../src/push';
import { call, client, signIn, testEnv, type Client } from './helpers';

// Neutral words only: no religious text belongs in a test.
const draft = (extra: Record<string, unknown> = {}) => ({
  kind: 'news',
  titleAr: 'عنوان تجريبي',
  bodyAr: 'نص تجريبي',
  platform: 'all',
  religious: false,
  endsAt: new Date(Date.now() + 5 * 86400_000).toISOString(),
  ...extra,
});
const confirmed = (d: Record<string, unknown>) => ({
  ...d,
  confirm: { title: d.titleAr, platform: d.platform, startsAt: d.startsAt ?? '' },
});
/** Noon in Cairo, [days] from now. */
const noon = (days: number) => {
  const day = new Date(Date.now() + days * 86400_000).toISOString().slice(0, 10);
  return `${day}T10:00:00.000Z`;
};
const later = (days: number, extra: Record<string, unknown> = {}) =>
  confirmed(draft({ notify: true, startsAt: noon(days), endsAt: noon(days + 3), ...extra }));

const pair = (await crypto.subtle.generateKey(
  { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
  true,
  ['sign', 'verify'],
)) as CryptoKeyPair;
const der = (await crypto.subtle.exportKey('pkcs8', pair.privateKey)) as ArrayBuffer;
// Made for this run only.
const key = `-----BEGIN PRIVATE KEY-----\n${btoa(String.fromCharCode(...new Uint8Array(der)))}\n-----END PRIVATE KEY-----\n`;
const secret = JSON.stringify({ project_id: 'adhkari-544f1', client_email: 'push@adhkari-544f1.iam.gserviceaccount.com', private_key: key });

const doc = async () => (await (await call('/v1/app')).json()) as any;

let admin: Client;
beforeEach(async () => {
  admin = await signIn();
});
afterEach(() => {
  delete testEnv.FCM_SERVICE_ACCOUNT;
  forgetToken();
  vi.restoreAllMocks();
  vi.useRealTimers();
});

/** Google's two addresses, and the messages that reached the second. */
function google(answer = 200) {
  const sent: any[] = [];
  vi.spyOn(globalThis, 'fetch').mockImplementation(async (input, init) => {
    const url = String(input instanceof Request ? input.url : input);
    if (url === 'https://oauth2.googleapis.com/token') return Response.json({ access_token: 'test-token', expires_in: 3600 });
    expect(url).toBe('https://fcm.googleapis.com/v1/projects/adhkari-544f1/messages:send');
    sent.push(JSON.parse(init!.body as string).message);
    return answer === 200 ? Response.json({ name: 'x' }) : Response.json({ error: { status: 'PERMISSION_DENIED', message: 'secret words' } }, { status: answer });
  });
  return sent;
}

describe('the document of the app', () => {
  it('is empty, cached by its tag and the same for everybody', async () => {
    const first = await call('/v1/app');
    expect(await first.clone().json()).toEqual({ schema: 1, messages: [], switches: {}, hijri: [], latest: {}, past: [] });
    const etag = first.headers.get('ETag')!;
    expect(first.headers.get('Cache-Control')).toContain('public');
    expect((await call('/v1/app', { headers: { 'If-None-Match': etag } })).status).toBe(304);
    await admin.api('POST', 'messages', draft());
    expect((await call('/v1/app', { headers: { 'If-None-Match': etag } })).status).toBe(200);
  });

  it('has a message from its start to its end or until it is stopped', async () => {
    const { message } = await admin.api('POST', 'messages', draft({ action: { type: 'screen', value: 'qibla' } }));
    await admin.api('POST', 'messages', draft({ startsAt: noon(2), endsAt: noon(3) }));
    expect((await doc()).messages).toEqual([
      expect.objectContaining({ id: message.id, notify: false, push: false, action: { type: 'screen', value: 'qibla' } }),
    ]);
    await admin.api('POST', `messages/${message.id}/stop`, {});
    expect((await doc()).messages).toEqual([]);
    const { messages } = await admin.api('GET', 'messages');
    expect(messages.find((m: any) => m.id === message.id)).toMatchObject({ stoppedBy: 'owner', createdBy: 'owner' });
    await admin.api('PUT', `messages/${message.id}`, draft(), 409);
  });
});

describe('the messages that ended', () => {
  const at = (days: number) => new Date(Date.parse(noon(1)) + days * 86400_000).toISOString();
  const shown = async (time: string) => (await (await appDocument(testEnv, new Request('https://test/v1/app'), Date.parse(time))).json()) as any;

  it('stay for thirty days in the shape of the live ones, unless they were stopped', async () => {
    const { message } = await admin.api('POST', 'messages', draft({ startsAt: noon(1), endsAt: noon(2) }));
    const other = (await admin.api('POST', 'messages', draft({ startsAt: noon(1), endsAt: noon(2) }))).message;
    const live = await shown(at(0.5));
    expect([live.messages.length, live.past]).toEqual([2, []]);
    await admin.api('POST', `messages/${other.id}/stop`, {});
    const after = await shown(at(2));
    expect(after.messages).toEqual([]);
    expect(after.past).toEqual([live.messages.find((m: any) => m.id === message.id)]);
    expect(after.pastCut).toBeUndefined();
    expect((await shown(new Date(Date.parse(noon(2)) + 31 * 86400_000).toISOString())).past).toEqual([]);
  });

  it('are cut to what an app accepts, and the cut is named', async () => {
    const long = 'ا'.repeat(300);
    for (let i = 0; i < 40; i++) {
      await admin.api('POST', 'messages', draft({ startsAt: noon(1), endsAt: at(1 + i / 100), bodyAr: long, titleEn: 't', bodyEn: 'b'.repeat(300) }));
    }
    const response = await appDocument(testEnv, new Request('https://test/v1/app'), Date.parse(at(3)));
    const text = await response.text();
    expect(new TextEncoder().encode(text).length).toBeLessThan(64 * 1024);
    const data = JSON.parse(text);
    expect(data.past.length).toBeGreaterThan(10);
    expect(data.past.length).toBeLessThanOrEqual(30);
    // Everything that ends after the cut is there.
    expect(data.past.every((m: any) => m.endsAt >= data.pastCut)).toBe(true);
    expect(data.pastCut).toBeTruthy();
  });
});

describe('what a message must be', () => {
  it.each([
    [{ kind: 'ad' }, 'kind'],
    [{ titleAr: '' }, 'titleAr'],
    [{ titleAr: 'ا'.repeat(61) }, 'titleAr'],
    [{ bodyAr: 'ا'.repeat(301) }, 'bodyAr'],
    [{ titleEn: 'Only a title' }, 'bodyEn'],
    [{ platform: 'web' }, 'platform'],
    [{ minVersion: '1.2' }, 'minVersion'],
    [{ minVersion: '2.0.0', maxVersion: '1.0.0' }, 'maxVersion'],
    [{ endsAt: '2020-01-01T00:00:00Z' }, 'endsAt'],
    [{ action: { type: 'web', value: 'https://example.org' } }, 'action'],
    [{ action: { type: 'screen', value: 'https://example.org' } }, 'action'],
    [{ action: { type: 'item', value: 'nothing' } }, 'action'],
  ])('refuses %o', async (bad, field) => {
    const answer = await admin.api('POST', 'messages', draft(bad), 422);
    expect(answer.field).toBe(field);
  });

  it('asks for source, reviewer and tick when it holds religious text', async () => {
    const plain = draft({ religious: undefined });
    expect((await admin.api('POST', 'messages', plain, 422)).missing).toEqual(['source', 'reviewedBy', 'review']);
    expect((await admin.api('POST', 'messages', draft({ bodyAr: 'نص \ufdfa' }), 422)).error).toBe('cannot_publish');
    await admin.api('POST', 'messages', { ...plain, source: 'test source', reviewedBy: 'test', reviewConfirmed: true });
    expect((await doc()).messages[0].source).toBe('test source');
  });

  it('is for managers only', async () => {
    await admin.api('POST', 'admins', { username: 'reader', password: 'reader password 1', role: 'reviewer', current: 'correct horse battery' });
    const login = await call('/admin/api/login', { method: 'POST', body: { username: 'reader', password: 'reader password 1' } });
    const reviewer = client(login.headers.get('Set-Cookie')!.split(';')[0]);
    for (const [method, path] of [
      ['GET', 'messages'], ['POST', 'messages'], ['POST', 'messages/test'], ['PUT', 'messages/x'], ['POST', 'messages/x/stop'],
      ['GET', 'app'], ['PUT', 'app/switches'], ['PUT', 'app/hijri'], ['PUT', 'app/latest'],
    ]) {
      await reviewer.api(method, path, method === 'GET' ? undefined : {}, 403);
    }
    expect((await call('/admin/api/messages')).status).toBe(401);
  });
});

describe('a notification', () => {
  it('asks to be confirmed with its title, audience and time', async () => {
    const d = draft({ notify: true, startsAt: noon(1), endsAt: noon(2) });
    expect((await admin.api('POST', 'messages', d, 409)).error).toBe('confirm_needed');
    const other = { ...confirmed(d), platform: 'android' };
    expect((await admin.api('POST', 'messages', other, 409)).error).toBe('confirm_needed');
    await admin.api('POST', 'messages', confirmed(d));
  });

  it('may be sent any number of times a day', async () => {
    testEnv.FCM_SERVICE_ACCOUNT = secret;
    const sent = google();
    await admin.api('POST', 'messages', later(1, { platform: 'android' }));
    await admin.api('POST', 'messages', later(1, { platform: 'android' }));
    await pushDue(testEnv, Date.parse(noon(1)));
    expect(sent).toHaveLength(2);
    const { messages } = await admin.api('GET', 'messages');
    expect(messages.map((m: { sends: number }) => m.sends)).toEqual([1, 1]);
  });

  it('knows the night in Cairo, and refuses nothing for it', async () => {
    // Cairo is two hours ahead of UTC in winter.
    expect(isQuiet(Date.parse('2027-01-10T21:00:00Z'))).toBe(true);
    expect(isQuiet(Date.parse('2027-01-10T20:59:00Z'))).toBe(false);
    expect(isQuiet(Date.parse('2027-01-10T04:59:00Z'))).toBe(true);
    expect(isQuiet(Date.parse('2027-01-10T05:00:00Z'))).toBe(false);
    testEnv.FCM_SERVICE_ACCOUNT = secret;
    const sent = google();
    const night = `${noon(3).slice(0, 10)}T22:30:00.000Z`;
    await admin.api('POST', 'messages', confirmed(draft({ notify: true, startsAt: night, endsAt: noon(5) })));
    await pushDue(testEnv, Date.parse(night) + 60_000);
    expect(sent).toHaveLength(1);
  });

  it('goes into the history', async () => {
    const { message } = await admin.api('POST', 'messages', later(1));
    await admin.api('POST', `messages/${message.id}/stop`, {});
    const { history } = await admin.api('GET', 'history');
    expect(history.map((h: any) => h.action)).toEqual(expect.arrayContaining(['msg_create', 'msg_stop']));
  });
});

describe('push', () => {
  /** Google, as the Worker sees it. */
  it('signs a request for a token that the key can check', async () => {
    const jwt = await assertion(JSON.parse(secret), 1_000_000_000_000);
    const [, claims, signature] = jwt.split('.');
    expect(JSON.parse(atob(claims.replace(/-/g, '+').replace(/_/g, '/')))).toMatchObject({
      iss: 'push@adhkari-544f1.iam.gserviceaccount.com',
      aud: 'https://oauth2.googleapis.com/token',
      iat: 1_000_000_000,
      exp: 1_000_003_600,
    });
    expect(signature.length).toBeGreaterThan(300);
  });

  it('is off without the secret, and the card still goes out', async () => {
    const spy = vi.spyOn(globalThis, 'fetch');
    expect((await admin.api('GET', 'messages')).push.ready).toBe(false);
    const { message } = await admin.api('POST', 'messages', later(1));
    expect(message.pushState).toBe('off');
    await pushDue(testEnv, Date.parse(noon(1)));
    expect((await admin.api('POST', 'messages/test', draft(), 409)).error).toBe('push_not_set_up');
    expect(spy).not.toHaveBeenCalled();
  });

  it('sends what is due once, per language, and says Google accepted it', async () => {
    testEnv.FCM_SERVICE_ACCOUNT = secret;
    const sent = google();
    const { message } = await admin.api('POST', 'messages', later(1, { titleEn: 'Test', bodyEn: 'Words', action: { type: 'store' } }));
    expect(message.pushState).toBe('pending');
    await pushDue(testEnv, Date.parse(noon(1)) - 60_000);
    expect(sent).toHaveLength(0);
    await pushDue(testEnv, Date.parse(noon(1)));
    await pushDue(testEnv, Date.parse(noon(1)) + 300_000);
    expect(sent.map((m) => m.condition)).toEqual([
      "'all' in topics && 'lang-ar' in topics",
      "'all' in topics && 'lang-en' in topics",
    ]);
    expect(sent[1].notification).toEqual({ title: 'Test', body: 'Words' });
    expect(sent[0].data).toEqual({ id: message.id, action: 'store:' });
    expect(sent[0].token).toBeUndefined();
    const after = (await admin.api('GET', 'messages')).messages[0];
    expect(after).toMatchObject({ pushState: 'sent', pushError: '' });
    // Editing it never sends it again.
    await admin.api('PUT', `messages/${message.id}`, { ...later(1), baseUpdatedAt: after.updatedAt });
    await pushDue(testEnv, Date.parse(noon(1)) + 600_000);
    expect(sent).toHaveLength(2);
  });

  it('keeps the error of Google without its message, and does not try again', async () => {
    testEnv.FCM_SERVICE_ACCOUNT = secret;
    const sent = google(403);
    await admin.api('POST', 'messages', later(1));
    await pushDue(testEnv, Date.parse(noon(1)));
    await pushDue(testEnv, Date.parse(noon(1)) + 300_000);
    expect(sent).toHaveLength(1);
    const { messages } = await admin.api('GET', 'messages');
    expect(messages[0]).toMatchObject({ pushState: 'failed', pushError: 'fcm 403 PERMISSION_DENIED' });
  });

  it('tests to the test topic only, and keeps nothing', async () => {
    testEnv.FCM_SERVICE_ACCOUNT = secret;
    const sent = google();
    await admin.api('POST', 'messages/test', draft({ platform: 'android', notify: true }));
    expect(sent.map((m) => m.condition)).toEqual(["'test-android' in topics"]);
    expect((await admin.api('GET', 'messages')).messages).toEqual([]);
  });

  it('stays sent, with the error, when only some phones got it', async () => {
    testEnv.FCM_SERVICE_ACCOUNT = secret;
    let sends = 0;
    vi.spyOn(globalThis, 'fetch').mockImplementation(async (input) => {
      const url = String(input instanceof Request ? input.url : input);
      if (url === 'https://oauth2.googleapis.com/token') return Response.json({ access_token: 'test-token', expires_in: 3600 });
      return ++sends === 1 ? Response.json({ name: 'ok' }) : Response.json({ error: { status: 'UNAVAILABLE' } }, { status: 503 });
    });
    await admin.api('POST', 'messages', later(1, { titleEn: 'Test', bodyEn: 'Words' }));
    await pushDue(testEnv, Date.parse(noon(1)));
    const [message] = (await admin.api('GET', 'messages')).messages;
    expect(message).toMatchObject({ pushState: 'sent', pushError: 'fcm 503 UNAVAILABLE' });
    const shown = await appDocument(testEnv, new Request('https://test/v1/app'), Date.parse(noon(1)));
    expect((await shown.json<{ messages: { push: boolean }[] }>()).messages[0].push).toBe(true);
  });

  it('can be sent again once the key is there, and two presses send once', async () => {
    const { message } = await admin.api('POST', 'messages', confirmed(draft({ notify: true })));
    expect(message.pushState).toBe('off');
    expect((await admin.api('POST', `messages/${message.id}/push`, {}, 409)).error).toBe('push_not_set_up');
    testEnv.FCM_SERVICE_ACCOUNT = secret;
    const sent = google();
    const answers = await Promise.all(
      [1, 2].map(() => call(`/admin/api/messages/${message.id}/push`, { method: 'POST', body: {}, cookie: admin.cookie })),
    );
    expect(answers.map((r) => r.status).sort()).toEqual([200, 409]);
    expect(sent).toHaveLength(1);
    await admin.api('POST', `messages/${message.id}/push`, {}, 409);
    const [after] = (await admin.api('GET', 'messages')).messages;
    expect(after).toMatchObject({ pushState: 'sent', pushError: '', sends: 1 });
  });

  it('sends again only to what failed', async () => {
    testEnv.FCM_SERVICE_ACCOUNT = secret;
    const conditions: string[] = [];
    let broken = true;
    vi.spyOn(globalThis, 'fetch').mockImplementation(async (input, init) => {
      if (String(input).includes('oauth2')) return Response.json({ access_token: 't', expires_in: 3600 });
      const { condition } = JSON.parse(init!.body as string).message;
      conditions.push(condition);
      return broken && condition.includes('lang-en') ? new Response('{}', { status: 503 }) : Response.json({});
    });
    const { message } = await admin.api('POST', 'messages', confirmed(draft({ notify: true, titleEn: 't', bodyEn: 'b' })));
    expect([message.pushState, message.pushError]).toEqual(['sent', 'fcm 503']);
    broken = false;
    conditions.length = 0;
    const again = await admin.api('POST', `messages/${message.id}/push`, {});
    expect(conditions).toEqual([expect.stringContaining('lang-en')]);
    expect(again.message).toMatchObject({ pushState: 'sent', pushError: '', sends: 2 });
  });

  it('counts the tries on the test phones', async () => {
    testEnv.FCM_SERVICE_ACCOUNT = secret;
    google();
    const { message } = await admin.api('POST', 'messages', { ...draft(), tested: 2 });
    expect(message.tests).toBe(2);
    await admin.api('POST', 'messages/test', { ...draft(), id: message.id });
    expect((await admin.api('GET', 'messages')).messages[0].tests).toBe(3);
  });

  it('reaches the released versions with "lower than" and says which', async () => {
    testEnv.FCM_SERVICE_ACCOUNT = secret;
    const sent = google();
    await admin.api('PUT', 'app/latest', { android: '2.1.0', ios: '' });
    await admin.api('POST', 'messages', later(1, { belowVersion: '2.1.0' }));
    await pushDue(testEnv, Date.parse(noon(1)));
    // 2.0.0 was never saved as the newest.
    expect(sent.map((m) => m.condition)).toEqual([
      "'ver-android-ar-2.0.0' in topics || 'ver-ios-ar-2.0.0' in topics",
      "'ver-android-en-2.0.0' in topics || 'ver-ios-en-2.0.0' in topics",
    ]);
    const shown = await appDocument(testEnv, new Request('https://test/v1/app'), Date.parse(noon(1)));
    expect((await shown.json<{ messages: { pushTo?: string[] }[] }>()).messages[0].pushTo).toEqual(['android-2.0.0', 'ios-2.0.0']);
  });

  it('names the older versions for "lower than", five in a send', () => {
    const versions = { android: ['1.11.0', '1.11.1', '1.12.0', '1.13.0', '1.14.0', '1.15.0', '2.0.0'], ios: ['1.11.0'] };
    const list = targets({ platform: 'android', belowVersion: '2.0.0', english: false }, versions);
    expect(list.map((t) => t.condition.split(' || ').length)).toEqual([5, 1, 5, 1]);
    expect(list[0].condition).toContain("'ver-android-ar-1.11.0' in topics");
    expect(list.every((t) => !t.condition.includes('2.0.0'))).toBe(true);
    expect(targets({ platform: 'ios', belowVersion: '1.11.0', english: false }, versions)).toEqual([]);
  });

  it('is not used for bounds that topics cannot say', async () => {
    testEnv.FCM_SERVICE_ACCOUNT = secret;
    const { message } = await admin.api('POST', 'messages', later(1, { minVersion: '1.11.0' }));
    expect(message.pushState).toBe('unsupported');
  });
});

describe('checking the key', () => {
  const check = async () => (await admin.api('POST', 'push-check', {})) as { ok: boolean; steps: { id: string; ok: boolean; detail?: string }[] };
  const last = async () => (await check()).steps.at(-1)!;

  it('names the step that fails, and another project as wrong', async () => {
    expect(await last()).toEqual({ id: 'secret', ok: false });
    testEnv.FCM_SERVICE_ACCOUNT = '{';
    expect(await last()).toEqual({ id: 'json', ok: false });
    testEnv.FCM_SERVICE_ACCOUNT = '{"project_id": "adhkari-544f1"}';
    expect(await last()).toEqual({ id: 'key', ok: false });
    testEnv.FCM_SERVICE_ACCOUNT = secret.replaceAll('adhkari-544f1', 'other-project');
    expect(await last()).toEqual({ id: 'project', ok: false, detail: 'other-project' });
    expect((await admin.api('GET', 'messages')).push).toEqual({ ready: false, problem: 'wrong_project' });
    testEnv.FCM_SERVICE_ACCOUNT = JSON.stringify({ ...JSON.parse(secret), private_key: '-----BEGIN PRIVATE KEY-----\nAAAA\n-----END PRIVATE KEY-----' });
    expect(await last()).toEqual({ id: 'sign', ok: false });
  });

  it('asks Google to check a message and delivers none', async () => {
    testEnv.FCM_SERVICE_ACCOUNT = secret;
    const bodies: any[] = [];
    let refuse = '';
    vi.spyOn(globalThis, 'fetch').mockImplementation(async (input, init) => {
      const url = String(input);
      if (url.includes('oauth2')) {
        return refuse === 'auth' ? Response.json({ error: 'invalid_grant' }, { status: 400 }) : Response.json({ access_token: 't', expires_in: 3600 });
      }
      bodies.push(JSON.parse(init!.body as string));
      return refuse ? Response.json({ error: { status: 'PERMISSION_DENIED' } }, { status: 403 }) : Response.json({});
    });
    const fine = await check();
    expect([fine.ok, fine.steps.map((s) => s.id)]).toEqual([true, ['secret', 'json', 'key', 'project', 'sign', 'auth', 'send']]);
    expect(bodies).toHaveLength(1);
    expect(bodies[0].validate_only).toBe(true);
    expect(JSON.stringify(fine)).not.toContain('PRIVATE');
    refuse = 'send';
    expect(await last()).toEqual({ id: 'send', ok: false, detail: 'fcm 403 PERMISSION_DENIED' });
    refuse = 'auth';
    expect(await last()).toEqual({ id: 'auth', ok: false, detail: 'auth 400 invalid_grant' });
  });
});

describe('switches, the Hijri correction and versions', () => {
  it('keeps them for the app, with a reason for what is off', async () => {
    await admin.api('PUT', 'app/switches', { switches: { library: { on: false } } }, 422);
    await admin.api('PUT', 'app/switches', { switches: { other: { on: false, reasonAr: 'سبب' } } }, 422);
    await admin.api('PUT', 'app/switches', { switches: { library: { on: false, reasonAr: 'سبب تجريبي' }, adhan: { on: true } } });
    await admin.api('PUT', 'app/hijri', { hijri: [{ country: 'EGY', year: 1448, month: 9, days: 3 }] }, 422);
    await admin.api('PUT', 'app/hijri', { hijri: [{ country: 'EG', year: 1448, month: 9, days: 1 }] }, 422);
    await admin.api('PUT', 'app/hijri', { hijri: [{ country: 'EGY', year: 1448, month: 9, days: -1 }] });
    await admin.api('PUT', 'app/latest', { android: '1.12', ios: '' }, 422);
    await admin.api('PUT', 'app/latest', { android: '1.11.0', ios: '' });
    const next = await admin.api('PUT', 'app/latest', { android: '1.12.0', ios: '' });
    // With the released ones, which are always there.
    expect(next.versions.android).toEqual(['1.11.0', '1.12.0', '2.0.0']);
    expect(await doc()).toMatchObject({
      switches: { library: { on: false, reason: { ar: 'سبب تجريبي' } }, adhan: { on: true } },
      hijri: [{ country: 'EGY', year: 1448, month: 9, days: -1 }],
      latest: { android: '1.12.0' },
    });
    const { history } = await admin.api('GET', 'history');
    expect(history.map((h: any) => h.action)).toEqual(expect.arrayContaining(['switch_off', 'hijri_set', 'latest_set']));
  });
});

describe('backup', () => {
  it('has messages and settings, and restores messages stopped', async () => {
    await admin.api('POST', 'messages', draft());
    await admin.api('PUT', 'app/latest', { android: '1.11.0', ios: '' });
    const data = await admin.api('GET', 'export');
    expect(data.app.messages).toHaveLength(1);
    await testEnv.DB.prepare('DELETE FROM messages').run();
    await testEnv.DB.prepare("DELETE FROM meta WHERE k LIKE 'app_%'").run();
    const done = await admin.api('POST', 'import', { categories: [], items: [], app: data.app });
    expect(done.app).toEqual({ messages: 1, skipped: 0 });
    expect((await doc()).messages).toEqual([]);
    expect((await doc()).latest).toEqual({ android: '1.11.0' });
  });
});
