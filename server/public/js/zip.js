// A plain ZIP without compression (pictures do not shrink), enough to write and read a backup.

const table = Uint32Array.from({ length: 256 }, (_, n) => {
  for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1;
  return n >>> 0;
});

function crc32(bytes) {
  let c = 0xffffffff;
  for (const b of bytes) c = table[(c ^ b) & 255] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function record(size, fields) {
  const bytes = new Uint8Array(size);
  const view = new DataView(bytes.buffer);
  for (const [at, value, width] of fields) view[width === 4 ? 'setUint32' : 'setUint16'](at, value, true);
  return bytes;
}

export function writeZip(files) {
  const parts = [];
  const central = [];
  let offset = 0;
  for (const { name, bytes } of files) {
    const path = new TextEncoder().encode(name);
    const common = [[0, bytes.length], [4, bytes.length]];
    const crc = crc32(bytes);
    const local = record(30, [[0, 0x04034b50, 4], [4, 20], [14, crc, 4], ...common.map(([a, v]) => [18 + a, v, 4]), [26, path.length]]);
    parts.push(local, path, bytes);
    central.push(record(46, [[0, 0x02014b50, 4], [4, 20], [6, 20], [16, crc, 4], ...common.map(([a, v]) => [20 + a, v, 4]), [28, path.length], [42, offset, 4]]), path);
    offset += 30 + path.length + bytes.length;
  }
  const size = central.reduce((n, p) => n + p.length, 0);
  const end = record(22, [[0, 0x06054b50, 4], [8, files.length], [10, files.length], [12, size, 4], [16, offset, 4]]);
  return new Blob([...parts, ...central, end], { type: 'application/zip' });
}

/** Returns name -> Uint8Array. Only stored (uncompressed) entries, which is what writeZip makes. */
export async function readZip(blob) {
  const all = new Uint8Array(await blob.arrayBuffer());
  const view = new DataView(all.buffer);
  const bad = () => Object.assign(new Error('bad_zip'), { code: 'bad_zip' });
  let end = all.length - 22;
  while (end >= 0 && view.getUint32(end, true) !== 0x06054b50) end--;
  if (end < 0) throw bad();
  const files = new Map();
  let at = view.getUint32(end + 16, true);
  for (let i = view.getUint16(end + 10, true); i > 0; i--) {
    if (view.getUint32(at, true) !== 0x02014b50 || view.getUint16(at + 10, true) !== 0) throw bad();
    const size = view.getUint32(at + 20, true);
    const nameLength = view.getUint16(at + 28, true);
    const local = view.getUint32(at + 42, true);
    const name = new TextDecoder().decode(all.subarray(at + 46, at + 46 + nameLength));
    const start = local + 30 + view.getUint16(local + 26, true) + view.getUint16(local + 28, true);
    files.set(name, all.subarray(start, start + size));
    at += 46 + nameLength + view.getUint16(at + 30, true) + view.getUint16(at + 32, true);
  }
  return files;
}
