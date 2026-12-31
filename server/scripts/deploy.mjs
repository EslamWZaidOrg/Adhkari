// Deploys to the Cloudflare account of CLOUDFLARE_API_TOKEN (or of `wrangler login`). Makes the
// database and the media namespace if wrangler.jsonc has no real ids, applies migrations, deploys.
import { execFileSync } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { readFileSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { embed } from './embed.mjs';

process.chdir(fileURLToPath(new URL('..', import.meta.url)));
// Started through node itself: "npx" cannot be spawned this way on Windows.
const require = createRequire(import.meta.url);
const bin = (pack, file) => join(dirname(require.resolve(`${pack}/package.json`)), file);
const wranglerJs = bin('wrangler', 'bin/wrangler.js');
const env = { ...process.env, CI: '1' };
const run = (...args) => execFileSync(process.execPath, [wranglerJs, ...args], { stdio: 'inherit', env });
const read = (args, input) =>
  execFileSync(process.execPath, [wranglerJs, ...args], { encoding: 'utf8', env, input, stdio: ['pipe', 'pipe', 'inherit'] });
/** wrangler may print a banner before the JSON. */
const readJson = (...args) => JSON.parse(read(args).replace(/^[^[{]*(?=[[{])/, ''));

/** Finds a resource by its name, making it first if it is not there. */
function ensure(list, matches, create) {
  let found = list().find(matches);
  if (!found) {
    create();
    found = list().find(matches);
  }
  if (!found) throw new Error('The resource was not found after it was created.');
  return found;
}

let source = readFileSync('wrangler.jsonc', 'utf8');
const original = source;
const active = source.replace(/^\s*\/\/.*$/gm, '');
const noDatabase = '00000000-0000-0000-0000-000000000000';
const noNamespace = '"00000000000000000000000000000000"';

if (source.includes(noDatabase)) {
  const name = active.match(/"database_name": "([^"]+)"/)[1];
  const database = ensure(
    () => readJson('d1', 'list', '--json'),
    (d) => d.name === name,
    () => run('d1', 'create', name),
  );
  source = source.replace(noDatabase, database.uuid);
}
if (source.includes(noNamespace)) {
  const title = 'adhkari-library-media';
  const namespace = ensure(
    () => readJson('kv', 'namespace', 'list'),
    (n) => n.title === title,
    () => run('kv', 'namespace', 'create', title),
  );
  source = source.replace(noNamespace, `"${namespace.id}"`);
}
const bucket = active.match(/"bucket_name": "([^"]+)"/)?.[1];
if (bucket) {
  try {
    execFileSync(process.execPath, [wranglerJs, 'r2', 'bucket', 'create', bucket], { env, stdio: 'pipe' });
  } catch (e) {
    if (!/already (exists|own)|10004/i.test(`${e.stdout}${e.stderr}`)) throw e;
  }
}

// Behind a proxy that replaces the Authorization header, the one-time token of the asset upload is
// lost. There the dashboard goes inside the Worker instead.
if (process.env.EMBED_DASHBOARD) {
  embed();
  execFileSync(process.execPath, [bin('typescript', 'bin/tsc'), '--noEmit', '-p', 'tsconfig.embed.json'], { stdio: 'inherit' });
  const without = source.replace(/^\s*"assets": \{[\s\S]*?^ {2}\},\n/m, '').replace('"main": "src/index.ts"', '"main": ".embed/entry.ts"');
  if (without.includes('"assets"') || !without.includes('.embed/entry.ts')) throw new Error('wrangler.jsonc has an unexpected shape.');
  source = without;
}

// Next to wrangler.jsonc, so that its relative paths still hold. Ignored by git.
const config = source === original ? 'wrangler.jsonc' : 'wrangler.deploy.jsonc';
if (source !== original) writeFileSync(config, source);
run('d1', 'migrations', 'apply', 'DB', '--remote', '-c', config);
run('deploy', '-c', config);

// On Cloudflare's own build machine only, whose log the account owner alone reads: the first time,
// make the setup code and show it there. Elsewhere a log may end up in a chat, so nothing is made.
if (process.env.WORKERS_CI) {
  try {
    const admins = readJson('d1', 'execute', 'DB', '--remote', '-c', config, '--json', '--command', 'SELECT COUNT(*) AS n FROM admins');
    const secrets = readJson('secret', 'list', '-c', config, '--format', 'json');
    if (admins[0].results[0].n === 0 && !secrets.some((s) => s.name === 'SETUP_TOKEN')) {
      const code = randomBytes(18).toString('hex');
      read(['secret', 'put', 'SETUP_TOKEN', '-c', config], code);
      console.log(`\n==================================================\nSETUP CODE (كود الإعداد): ${code}\n==================================================\n`);
    }
  } catch {
    console.log('Could not make SETUP_TOKEN. Add it by hand: see docs/SERVER.md.');
  }
}
console.log('\nDone. Open the address above; docs/SERVER.md has the next steps.');
