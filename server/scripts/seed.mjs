// Placeholder content for local work. Neutral words only: never religious text.
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdirSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { deflateSync } from 'node:zlib';

process.chdir(fileURLToPath(new URL('..', import.meta.url)));
const persist = process.env.PERSIST ? ['--persist-to', process.env.PERSIST] : [];
const wrangler = (...args) => execFileSync(process.execPath, ['node_modules/wrangler/bin/wrangler.js', ...args, '--local', ...persist], { stdio: ['ignore', 'ignore', 'inherit'], env: { ...process.env, CI: '1' } });
const dir = '.wrangler/seed';
mkdirSync(dir, { recursive: true });

const table = Array.from({ length: 256 }, (_, n) => {
  for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1;
  return n >>> 0;
});
const crc = (b) => (b.reduce((c, x) => table[(c ^ x) & 255] ^ (c >>> 8), 0xffffffff) ^ 0xffffffff) >>> 0;
function chunk(type, data) {
  const out = Buffer.alloc(12 + data.length);
  out.writeUInt32BE(data.length, 0);
  out.write(type, 4);
  data.copy(out, 8);
  out.writeUInt32BE(crc(out.subarray(4, 8 + data.length)), 8 + data.length);
  return out;
}
/** A plain gradient with a band, as a real PNG. */
function picture(width, height, [r, g, b]) {
  const rows = Buffer.alloc(height * (width * 3 + 1));
  for (let y = 0; y < height; y++) {
    const band = Math.abs(y - height / 2) < height / 40;
    const k = 1 - (0.35 * y) / height;
    for (let x = 0; x < width; x++) {
      const at = y * (width * 3 + 1) + 1 + x * 3;
      rows.set(band && x > width / 4 && x < (width * 3) / 4 ? [233, 197, 141] : [r * k, g * k, b * k], at);
    }
  }
  const head = Buffer.alloc(13);
  head.writeUInt32BE(width, 0);
  head.writeUInt32BE(height, 4);
  head.set([8, 2, 0, 0, 0], 8);
  return Buffer.concat([Buffer.from('\x89PNG\r\n\x1a\n', 'binary'), chunk('IHDR', head), chunk('IDAT', deflateSync(rows)), chunk('IEND', Buffer.alloc(0))]);
}

const q = (s) => (s === null ? 'NULL' : `'${String(s).replace(/'/g, "''")}'`);
const sql = [];
function media(bytes, width, height) {
  const name = `${createHash('sha256').update(bytes).digest('hex')}.png`;
  writeFileSync(`${dir}/${name}`, bytes);
  const metadata = JSON.stringify({ type: 'image/png', size: bytes.length });
  wrangler('kv', 'key', 'put', name, '--binding', 'MEDIA_KV', '--path', `${dir}/${name}`, '--metadata', metadata);
  sql.push(`INSERT OR IGNORE INTO media VALUES (${q(name)}, ${width}, ${height}, ${bytes.length}, '2026-01-01T00:00:00.000Z');`);
  return name;
}

wrangler('d1', 'migrations', 'apply', 'DB');
sql.push("INSERT OR IGNORE INTO categories VALUES ('general', 'قسم تجريبي', 'Sample', 1), ('more', 'قسم تجريبي ثان', 'Second sample', 2);");
const item = (n, type, category, title, state, extra = {}) => {
  const time = `2026-01-0${n}T10:00:00.000Z`;
  sql.push(`INSERT OR IGNORE INTO items (id, type, category, title, summary, religious, image, thumb, body, search, state, pinned, published_at, created_at, updated_at, updated_by)
    VALUES ('00000000-0000-4000-8000-00000000000${n}', ${q(type)}, ${q(category)}, ${q(title)}, 'ملخص تجريبي', 0, ${q(extra.image ?? null)}, ${q(extra.thumb ?? null)},
    ${q(JSON.stringify(extra.body ?? []))}, ${q(title)}, ${q(state)}, ${extra.pinned ? 1 : 0}, ${state === 'draft' ? 'NULL' : q(time)}, ${q(time)}, ${q(time)}, 'seed');`);
};
const body = [{ t: 'h', text: 'عنوان فرعي تجريبي' }, { t: 'p', text: 'هذه فقرة تجريبية لتجربة شكل المقال في المعاينة.' }, { t: 'li', text: 'بند تجريبي أول' }, { t: 'li', text: 'بند تجريبي ثان' }, { t: 'quote', text: 'اقتباس تجريبي', source: 'مصدر تجريبي' }];
const colors = [[30, 52, 84], [110, 80, 50], [40, 90, 70]];
colors.forEach((color, i) => {
  const image = media(picture(540, 960, color), 540, 960);
  const thumb = media(picture(270, 480, color), 270, 480);
  item(i + 1, 'image', i === 2 ? 'more' : 'general', `صورة تجريبية ${i + 1}`, i === 1 ? 'hidden' : 'published', { image, thumb, pinned: i === 0 });
});
item(4, 'article', 'general', 'مقال تجريبي', 'published', { body });
item(5, 'article', null, 'مسودة مقال تجريبي', 'draft', { body });
writeFileSync(`${dir}/seed.sql`, sql.join('\n'));
wrangler('d1', 'execute', 'DB', '--file', `${dir}/seed.sql`);
console.log('Local database migrated and seeded.');
