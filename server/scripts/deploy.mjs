// Deploys to the Cloudflare account of CLOUDFLARE_API_TOKEN (or of `wrangler login`):
// makes the database and the bucket if they are missing, applies migrations, deploys.
import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';

process.chdir(new URL('..', import.meta.url).pathname);
const env = { ...process.env, CI: '1' };
const run = (...args) => execFileSync('npx', ['wrangler', ...args], { stdio: 'inherit', env });
const read = (...args) => execFileSync('npx', ['wrangler', ...args], { encoding: 'utf8', env, stdio: ['ignore', 'pipe', 'inherit'] });

const source = readFileSync('wrangler.jsonc', 'utf8');
const name = source.match(/"database_name": "([^"]+)"/)[1];
const bucket = source.match(/"bucket_name": "([^"]+)"/)[1];
const databases = () => JSON.parse(read('d1', 'list', '--json'));

let database = databases().find((d) => d.name === name);
if (!database) {
  run('d1', 'create', name);
  database = databases().find((d) => d.name === name);
}
try {
  execFileSync('npx', ['wrangler', 'r2', 'bucket', 'create', bucket], { env, stdio: 'pipe' });
  console.log(`Created the bucket ${bucket}.`);
} catch (e) {
  const output = `${e.stdout}${e.stderr}`;
  if (!/already (exists|own)|10004/i.test(output)) {
    console.error(output);
    console.error('Could not create the bucket. Is R2 enabled on the account? See docs/SERVER.md.');
    process.exit(1);
  }
}

// Next to wrangler.jsonc, so that its relative paths still hold. Ignored by git.
writeFileSync('wrangler.deploy.jsonc', source.replace('00000000-0000-0000-0000-000000000000', database.uuid));
run('d1', 'migrations', 'apply', 'DB', '--remote', '-c', 'wrangler.deploy.jsonc');
run('deploy', '-c', 'wrangler.deploy.jsonc');
console.log('\nDone. First time: set the secret SETUP_TOKEN, then open the address above (docs/SERVER.md).');
