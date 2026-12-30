// Everything on this computer: local D1 and R2 under .wrangler/, no Cloudflare account needed.
import { execFileSync, spawn } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';

process.chdir(new URL('..', import.meta.url).pathname);
if (!existsSync('.dev.vars')) writeFileSync('.dev.vars', `SETUP_TOKEN=${randomBytes(18).toString('hex')}\n`);
execFileSync('node', ['scripts/seed.mjs'], { stdio: 'inherit' });
console.log(`\nDashboard: http://localhost:8787\nFirst time, the setup token is: ${readFileSync('.dev.vars', 'utf8').match(/SETUP_TOKEN=(.*)/)?.[1]}\n`);
spawn('npx', ['wrangler', 'dev', '--local', '--port', '8787', ...process.argv.slice(2)], { stdio: 'inherit' });
