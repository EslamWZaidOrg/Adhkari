// Removes the alpha channel of the PNG files of a folder: the store rejects it
// in screenshots. Usage: node store/flatten_png.mjs store/screenshots
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { crc32, deflateSync, inflateSync } from 'node:zlib';

const chunk = (type, data) => {
  const body = Buffer.concat([Buffer.from(type, 'ascii'), data]);
  const out = Buffer.alloc(body.length + 8);
  out.writeUInt32BE(data.length, 0);
  body.copy(out, 4);
  out.writeUInt32BE(crc32(body), body.length + 4);
  return out;
};

function flatten(png) {
  const width = png.readUInt32BE(16);
  const height = png.readUInt32BE(20);
  // Only 8 bit RGBA without interlacing, which is what Flutter writes.
  if (png[24] !== 8 || png[25] !== 6 || png[28] !== 0) return null;
  const data = [];
  for (let at = 8; at < png.length; at += png.readUInt32BE(at) + 12) {
    if (png.toString('ascii', at + 4, at + 8) === 'IDAT') {
      data.push(png.subarray(at + 8, at + 8 + png.readUInt32BE(at)));
    }
  }
  const raw = inflateSync(Buffer.concat(data));
  const stride = width * 4;
  const out = Buffer.alloc(height * (width * 3 + 1));
  let above = Buffer.alloc(stride);
  for (let y = 0; y < height; y++) {
    const start = y * (stride + 1);
    const filter = raw[start];
    const line = Buffer.from(raw.subarray(start + 1, start + 1 + stride));
    for (let x = 0; x < stride; x++) {
      const a = x < 4 ? 0 : line[x - 4];
      const b = above[x];
      const c = x < 4 ? 0 : above[x - 4];
      let predicted = 0;
      if (filter === 1) predicted = a;
      else if (filter === 2) predicted = b;
      else if (filter === 3) predicted = (a + b) >> 1;
      else if (filter === 4) {
        const p = a + b - c;
        const pa = Math.abs(p - a);
        const pb = Math.abs(p - b);
        const pc = Math.abs(p - c);
        predicted = pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
      }
      line[x] = (line[x] + predicted) & 255;
    }
    for (let x = 0; x < width; x++) {
      // Over white, for the rare pixel that is not opaque.
      const alpha = line[x * 4 + 3] / 255;
      for (let i = 0; i < 3; i++) {
        out[y * (width * 3 + 1) + 1 + x * 3 + i] = Math.round(
          line[x * 4 + i] * alpha + 255 * (1 - alpha),
        );
      }
    }
    above = line;
  }
  const header = Buffer.from(png.subarray(16, 29));
  header[9] = 2;
  return Buffer.concat([
    png.subarray(0, 8),
    chunk('IHDR', header),
    chunk('IDAT', deflateSync(out, { level: 9 })),
    chunk('IEND', Buffer.alloc(0)),
  ]);
}

const folder = process.argv[2];
if (!folder) throw new Error('Usage: node store/flatten_png.mjs <folder>');
for (const name of readdirSync(folder).filter((f) => f.endsWith('.png'))) {
  const file = join(folder, name);
  const flat = flatten(readFileSync(file));
  if (flat) writeFileSync(file, flat);
  console.log(name, flat ? 'flattened' : 'left as it is');
}
