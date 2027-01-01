// Publishes site/ to Cloudflare Pages, next to the copy on GitHub Pages.
//   CLOUDFLARE_ACCOUNT_ID=... CLOUDFLARE_API_TOKEN=... node tool/deploy_pages.mjs <project>
// Without CLOUDFLARE_API_TOKEN the requests carry no key: a proxy adds it.
//
// The files go inside one Worker, because the upload of single files uses a one-time key that such
// a proxy replaces.
import { createHash } from 'node:crypto';
import { readFileSync, readdirSync } from 'node:fs';
import { extname, join, relative } from 'node:path';

process.chdir(new URL('..', import.meta.url).pathname);
const project = process.argv[2];
const account = process.env.CLOUDFLARE_ACCOUNT_ID;
if (!project || !account) throw new Error('Usage: CLOUDFLARE_ACCOUNT_ID=... node tool/deploy_pages.mjs <project>');

// Where the other copy of the page lives; the page names it in its preview.
const github = 'https://ahmedsaeedzahran2515.github.io/Adhkari/';
const version = readFileSync('site/app.js', 'utf8').match(/const VERSION = '([\d.]+)'/)[1];
const api = `https://api.cloudflare.com/client/v4/accounts/${account}/pages/projects/${project}`;
const token = process.env.CLOUDFLARE_API_TOKEN;

async function call(url, init = {}) {
  const response = await fetch(url, { ...init, headers: token ? { Authorization: `Bearer ${token}` } : {} });
  const data = await response.json();
  if (!data.success) throw new Error(`${response.status} ${JSON.stringify(data.errors)}`);
  return data.result;
}

const types = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.webp': 'image/webp',
  '.ttf': 'font/ttf',
  '.txt': 'text/plain; charset=utf-8',
};

const { subdomain, production_branch: branch } = await call(api);
const origin = `https://${subdomain}/`;
const files = {};
for (const entry of readdirSync('site', { recursive: true, withFileTypes: true })) {
  if (!entry.isFile() || entry.name.startsWith('.')) continue;
  const path = join(entry.parentPath, entry.name);
  // site/web is the other web site, with a deploy of its own.
  if (relative('site', path).startsWith('web')) continue;
  const type = types[extname(path)];
  if (!type) throw new Error(`No content type for ${path}`);
  let bytes = readFileSync(path);
  // The link preview and the canonical address name the site they are on.
  if (path === join('site', 'index.html')) bytes = Buffer.from(bytes.toString('utf8').replaceAll(github, origin));
  files[`/${relative('site', path).replaceAll('\\', '/')}`] = {
    type,
    etag: `"${createHash('sha256').update(bytes).digest('hex').slice(0, 32)}"`,
    data: bytes.toString('base64'),
  };
}

const worker = `
const files = ${JSON.stringify(files)};
const store = 'https://play.google.com/store/apps/details?id=app.adhkari.android';
const headers = {
  'X-Content-Type-Options': 'nosniff',
  'X-Frame-Options': 'DENY',
  'Referrer-Policy': 'no-referrer',
  'Strict-Transport-Security': 'max-age=31536000',
};
const decoded = new Map();
function bytesOf(name) {
  if (!decoded.has(name)) decoded.set(name, Uint8Array.from(atob(files[name].data), (c) => c.charCodeAt(0)));
  return decoded.get(name);
}

export default {
  async fetch(request) {
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      return new Response(null, { status: 405, headers: { ...headers, Allow: 'GET' } });
    }
    const path = new URL(request.url).pathname;
    if (path === '/Adhkari.apk') return Response.redirect(store, 302);
    if (path === '/get') return Response.redirect(new URL('/get/', request.url), 301);
    const name = path.endsWith('/') ? path + 'index.html' : path;
    if (!Object.hasOwn(files, name)) return new Response('Not found', { status: 404, headers });
    const { type, etag } = files[name];
    const all = {
      ...headers,
      'Content-Type': type,
      ETag: etag,
      'Cache-Control': name.startsWith('/assets/') ? 'public, max-age=3600' : 'public, max-age=0, must-revalidate',
    };
    const known = (request.headers.get('If-None-Match') ?? '').split(',').map((t) => t.trim().replace(/^W\\//, ''));
    if (known.includes(etag)) return new Response(null, { status: 304, headers: all });
    return new Response(request.method === 'HEAD' ? null : bytesOf(name), { headers: all });
  },
};
`;

const bundle = new FormData();
bundle.set('metadata', JSON.stringify({ main_module: '_worker.js', bindings: [], compatibility_date: '2026-08-01' }));
bundle.set('_worker.js', new File([worker], '_worker.js', { type: 'application/javascript+module' }));
const packed = new Response(bundle);
const form = new FormData();
form.set('manifest', '{}');
form.set('branch', branch);
form.set('_worker.bundle', new File([await packed.arrayBuffer()], '_worker.bundle', { type: packed.headers.get('Content-Type') }));
const made = await call(`${api}/deployments`, { method: 'POST', body: form });
console.log(`Version ${version}: ${made.latest_stage?.name} ${made.latest_stage?.status}`);
console.log(origin);
