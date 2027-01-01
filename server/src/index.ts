import * as admin from './admin';
import { announceAgain, announceDue } from './announce';
import * as app from './app';
import * as auth from './auth';
import type { Admin, Env } from './env';
import { listHistory } from './history';
import { HttpError, json } from './http';
import * as pub from './public';
import * as reciters from './reciters';
import * as review from './review';
import * as counts from './stats';
import * as inbox from './submissions';
import { exportData, importData } from './transfer';

export { Hasher } from './hasher';

const PUSH_CRON = '*/5 * * * *';

interface Context {
  env: Env;
  request: Request;
  url: URL;
  admin: Admin;
  id: string;
}

type Handler = (c: Context) => Promise<Response>;

/** The admin API behind the session. `:id` matches one path segment. */
const routes: [string, string, Handler][] = [
  ['POST', 'logout', (c) => auth.logout(c.env, c.request, false, c.admin)],
  ['POST', 'logout-all', (c) => auth.logout(c.env, c.request, true, c.admin)],
  ['POST', 'password', (c) => auth.changePassword(c.env, c.request, c.admin)],
  ['GET', 'admins', (c) => auth.listAdmins(c.env)],
  ['POST', 'admins', (c) => auth.addAdmin(c.env, c.request, c.admin)],
  ['DELETE', 'admins/:id', (c) => auth.removeAdmin(c.env, c.request, c.admin, Number(c.id))],
  ['PUT', 'admins/:id', (c) => auth.setRole(c.env, c.request, c.admin, Number(c.id))],
  ['GET', 'overview', (c) => admin.overview(c.env, c.admin)],
  ['GET', 'history', (c) => listHistory(c.env)],
  ['GET', 'stats', (c) => counts.stats(c.env)],
  ['GET', 'popular', (c) => counts.popularAdmin(c.env)],
  ['GET', 'popular/choices', (c) => counts.popularChoices(c.env, c.url)],
  ['PUT', 'popular', (c) => counts.setPopular(c.env, c.request, c.admin)],
  ['GET', 'reciters', (c) => reciters.list(c.env, c.url)],
  ['PUT', 'reciters/:id', (c) => reciters.set(c.env, c.request, c.admin, c.id)],
  ['DELETE', 'reciters/:id', (c) => reciters.remove(c.env, c.admin, c.id)],
  ['POST', 'push-check', (c) => app.pushCheck(c.env)],
  ['POST', 'messages/:id/push', (c) => app.pushAgain(c.env, c.admin, c.id)],
  ['GET', 'messages', (c) => app.listMessages(c.env)],
  ['POST', 'messages', (c) => app.createMessage(c.env, c.request, c.admin)],
  ['POST', 'messages/test', (c) => app.testMessage(c.env, c.request, c.admin)],
  ['PUT', 'messages/:id', (c) => app.updateMessage(c.env, c.request, c.admin, c.id)],
  ['POST', 'messages/:id/stop', (c) => app.stopMessage(c.env, c.admin, c.id)],
  ['GET', 'app', (c) => app.getConfig(c.env)],
  ['PUT', 'app/switches', (c) => app.setSwitches(c.env, c.request, c.admin)],
  ['PUT', 'app/hijri', (c) => app.setHijri(c.env, c.request, c.admin)],
  ['PUT', 'app/latest', (c) => app.setLatest(c.env, c.request, c.admin)],
  ['GET', 'items', (c) => admin.listItems(c.env, c.url)],
  ['POST', 'items', (c) => admin.createItem(c.env, c.request, c.admin)],
  ['GET', 'items/:id', (c) => admin.getItem(c.env, c.request, c.id)],
  ['PUT', 'items/:id', (c) => admin.updateItem(c.env, c.request, c.admin, c.id)],
  ['POST', 'items/bulk', (c) => admin.bulk(c.env, c.request, c.admin)],
  ['POST', 'items/:id/move', (c) => admin.moveItem(c.env, c.request, c.admin, c.id)],
  ['POST', 'items/:id/schedule', (c) => admin.scheduleItem(c.env, c.request, c.admin, c.id)],
  ['POST', 'items/:id/state', (c) => admin.setState(c.env, c.request, c.admin, c.id)],
  ['POST', 'items/:id/notify', (c) => announceAgain(c.env, c.admin, c.id)],
  ['POST', 'items/:id/pin', (c) => admin.setPinned(c.env, c.request, c.admin, c.id)],
  ['POST', 'items/:id/restore', (c) => admin.restoreItem(c.env, c.request, c.admin, c.id)],
  ['DELETE', 'items/:id', (c) => admin.trashItem(c.env, c.admin, c.id, c.url.searchParams.get('forever') === '1')],
  ['GET', 'categories', (c) => admin.listCategories(c.env)],
  ['POST', 'categories', (c) => admin.createCategory(c.env, c.request, c.admin)],
  ['PUT', 'categories', (c) => admin.orderCategories(c.env, c.request, c.admin)],
  ['PUT', 'categories/:id', (c) => admin.renameCategory(c.env, c.request, c.admin, c.id)],
  ['DELETE', 'categories/:id', (c) => admin.deleteCategory(c.env, c.admin, c.id)],
  ['POST', 'media', (c) => admin.uploadMedia(c.env, c.request)],
  ['GET', 'submissions', (c) => inbox.list(c.env, c.url)],
  ['POST', 'submissions/:id/approve', (c) => inbox.approve(c.env, c.request, c.admin, c.id)],
  ['POST', 'submissions/:id/reject', (c) => inbox.reject(c.env, c.request, c.admin, c.id)],
  ['POST', 'submissions/:id/resolve', (c) => inbox.resolve(c.env, c.request, c.admin, c.id)],
  ['GET', 'review', (c) => review.list(c.env, c.url)],
  ['POST', 'review', (c) => review.upload(c.env, c.request, c.admin)],
  ['GET', 'review-export', (c) => review.download(c.env, c.url)],
  ['POST', 'review-approve-all', (c) => review.approveAll(c.env, c.request, c.admin)],
  ['GET', 'review/:id', (c) => review.get(c.env, c.url, c.id)],
  ['PUT', 'review/:id', (c) => review.decide(c.env, c.request, c.admin, c.id)],
  ['GET', 'export', (c) => exportData(c.env, c.url)],
  ['POST', 'import', (c) => importData(c.env, c.request, c.admin)],
];

/** All a reviewer may ask for. Anything not listed, also anything added later, is for admins. */
function reviewerMay(method: string, pattern: string): boolean {
  if (pattern === 'logout' || pattern === 'overview' || pattern === 'media') return true;
  // Telling everybody of an item is for admins, like the messages.
  if (pattern === 'items/:id/notify') return false;
  // What people send is decided by admins only.
  if (/^(items|categories)(\/|$)/.test(pattern)) return true;
  // Reading and deciding; the sheets themselves are loaded and taken out by an admin.
  if (pattern === 'review') return method === 'GET';
  return pattern === 'review/:id';
}

async function adminApi(env: Env, request: Request, url: URL, path: string): Promise<Response> {
  auth.checkCsrf(request);
  const method = request.method;
  if (method === 'GET' && path === 'status') return auth.status(env, request);
  if (method === 'POST' && path === 'setup') return auth.setup(env, request);
  if (method === 'POST' && path === 'login') return auth.login(env, request);
  const current = await auth.currentAdmin(env, request);
  if (!current) throw new HttpError(401, 'signed_out');
  for (const [m, pattern, handler] of routes) {
    if (m !== method) continue;
    const match = path.match(new RegExp(`^${pattern.replace(':id', '([A-Za-z0-9-]{1,64})')}$`));
    if (!match) continue;
    if (current.role !== 'admin' && !reviewerMay(method, pattern)) throw new HttpError(403, 'not_allowed');
    return handler({ env, request, url, admin: current, id: match[1] ?? '' });
  }
  throw new HttpError(404, 'not_found');
}

async function route(env: Env, request: Request, ctx: ExecutionContext): Promise<Response> {
  const url = new URL(request.url);
  const path = url.pathname;
  if (path.startsWith('/admin/api/')) return adminApi(env, request, url, path.slice('/admin/api/'.length));
  if (path.startsWith('/v1/') || path.startsWith('/media/')) {
    if (request.method === 'OPTIONS') return pub.preflight();
    // The one public write. The app is not a web page, so it gets no CORS: other sites cannot send it.
    if (path === '/v1/count') {
      if (request.method !== 'POST') return json({ error: 'method_not_allowed' }, 405, { Allow: 'POST' });
      return counts.count(env, request);
    }
    // The other public write, with no CORS either; reading it back tells only of the ids asked for.
    if (path === '/v1/submissions') {
      if (request.method === 'POST') return inbox.submit(env, request);
      if (request.method === 'GET') return inbox.states(env, url);
      return json({ error: 'method_not_allowed' }, 405, { Allow: 'GET, POST' });
    }
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      return json({ error: 'method_not_allowed' }, 405, { Allow: 'GET' });
    }
    if (path === '/v1/library') return pub.library(env, request, url);
    if (path === '/v1/app') return app.appDocument(env, request);
    if (path === '/v1/popular') return counts.popular(env, request);
    const id = path.match(/^\/v1\/items\/([A-Za-z0-9-]{1,64})$/);
    if (id) return pub.item(env, request, url, id[1]);
    if (path.startsWith('/media/')) return pub.media(env, request, path.slice('/media/'.length), ctx);
    throw new HttpError(404, 'not_found');
  }
  return env.ASSETS.fetch(request);
}

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    try {
      return await route(env, request, ctx);
    } catch (e) {
      if (e instanceof HttpError) {
        const retry = e.extra.retryAfter;
        const headers: Record<string, string> = retry ? { 'Retry-After': String(retry) } : {};
        return json({ error: e.code, ...e.extra }, e.status, headers);
      }
      console.error(e);
      return json({ error: 'server_error' }, 500);
    }
  },

  async scheduled(event: ScheduledController, env: Env): Promise<void> {
    // Every five minutes for the notifications that are due; once a day the clean-up.
    if (event.cron !== PUSH_CRON) await admin.maintain(env);
    else {
      await app.pushDue(env);
      await admin.runSchedule(env);
      // After the plan, so that what it just published is told of.
      await announceDue(env);
    }
  },
} satisfies ExportedHandler<Env>;
