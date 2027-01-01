import { defineConfig } from '@playwright/test';

// Two widths, each against its own fresh local server.
const sizes = [
  { name: 'phone', port: 8791, viewport: { width: 390, height: 844 }, hasTouch: true },
  { name: 'desktop', port: 8792, viewport: { width: 1280, height: 860 }, hasTouch: false },
];

export default defineConfig({
  testDir: './e2e',
  workers: 1,
  timeout: 300_000,
  // Encoding a picture can take long on a slow computer.
  expect: { timeout: 45_000 },
  reporter: [['list']],
  projects: sizes.map((s) => ({
    name: s.name,
    use: { baseURL: `http://localhost:${s.port}`, viewport: s.viewport, hasTouch: s.hasTouch, locale: 'ar-EG' },
  })),
  webServer: sizes.map((s) => ({
    command: `node e2e/serve.mjs ${s.port}`,
    url: `http://localhost:${s.port}/admin/api/status`,
    timeout: 400_000,
    reuseExistingServer: false,
  })),
});
