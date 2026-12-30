// A fresh, seeded local server for one test run.
import { execFileSync, spawn } from 'node:child_process';
import { rmSync } from 'node:fs';

process.chdir(new URL('..', import.meta.url).pathname);
const port = process.argv[2];
const state = `.wrangler/e2e-${port}`;
rmSync(state, { recursive: true, force: true });
execFileSync('node', ['scripts/seed.mjs'], { stdio: 'inherit', env: { ...process.env, PERSIST: state } });
const server = spawn(
  'npx',
  ['wrangler', 'dev', '--local', '--port', port, '--persist-to', state, '--var', 'SETUP_TOKEN:e2e-setup-token-0123456789', '--inspector-port', String(Number(port) + 1000)],
  { stdio: 'inherit' },
);
for (const signal of ['SIGINT', 'SIGTERM']) process.on(signal, () => server.kill(signal));
