import { HttpError } from './http';

export const MAX_IMAGE_BYTES = 4 * 1024 * 1024;
export const MAX_SIDE = 4096;

export type Ext = 'webp' | 'jpg' | 'png';
export const mimeOf: Record<Ext, string> = { webp: 'image/webp', jpg: 'image/jpeg', png: 'image/png' };

export interface ImageInfo {
  ext: Ext;
  width: number;
  height: number;
}

const bad = (code = 'bad_image') => new HttpError(422, code);
const ascii = (b: Uint8Array, at: number, n: number) => String.fromCharCode(...b.subarray(at, at + n));

function png(b: Uint8Array, v: DataView): ImageInfo {
  if (b.length < 45 || ascii(b, 12, 4) !== 'IHDR') throw bad();
  let at = 8;
  let data = false;
  while (at + 12 <= b.length) {
    const size = v.getUint32(at);
    const type = ascii(b, at + 4, 4);
    if (type === 'eXIf') throw bad('has_metadata');
    if (type === 'acTL') throw bad('animated');
    if (type === 'IDAT') data = true;
    at += 12 + size;
    if (type === 'IEND') {
      if (!data || at !== b.length) break;
      return { ext: 'png', width: v.getUint32(16), height: v.getUint32(20) };
    }
  }
  throw bad();
}

function jpeg(b: Uint8Array, v: DataView): ImageInfo {
  let at = 2;
  let size: ImageInfo | null = null;
  while (at + 4 <= b.length && b[at] === 0xff) {
    const marker = b[at + 1];
    if (marker === 0xff) {
      at++;
      continue;
    }
    const length = v.getUint16(at + 2);
    // APP1 holds EXIF (camera, place) or XMP.
    if (marker === 0xe1) throw bad('has_metadata');
    if (marker >= 0xc0 && marker <= 0xcf && marker !== 0xc4 && marker !== 0xc8 && marker !== 0xcc && at + 9 <= b.length) {
      size = { ext: 'jpg', height: v.getUint16(at + 5), width: v.getUint16(at + 7) };
    }
    if (marker === 0xda) {
      if (!size || b[b.length - 2] !== 0xff || b[b.length - 1] !== 0xd9) throw bad();
      return size;
    }
    at += 2 + length;
  }
  throw bad();
}

function webp(b: Uint8Array, v: DataView): ImageInfo {
  if (b.length < 30 || v.getUint32(4, true) + 8 !== b.length) throw bad();
  let at = 12;
  let canvas: ImageInfo | null = null;
  let frame: ImageInfo | null = null;
  while (at + 8 <= b.length) {
    const type = ascii(b, at, 4);
    const size = v.getUint32(at + 4, true);
    const data = at + 8;
    if (data + size > b.length) throw bad();
    if (type === 'EXIF' || type === 'XMP ') throw bad('has_metadata');
    if (type === 'ANIM' || type === 'ANMF') throw bad('animated');
    const u24 = (i: number) => b[i] | (b[i + 1] << 8) | (b[i + 2] << 16);
    if (type === 'VP8X' && size >= 10) canvas = { ext: 'webp', width: u24(data + 4) + 1, height: u24(data + 7) + 1 };
    if (type === 'VP8 ' && size >= 10 && ascii(b, data + 3, 3) === '\x9d\x01\x2a') {
      frame = { ext: 'webp', width: v.getUint16(data + 6, true) & 0x3fff, height: v.getUint16(data + 8, true) & 0x3fff };
    }
    if (type === 'VP8L' && size >= 5 && b[data] === 0x2f) {
      const bits = v.getUint32(data + 1, true);
      frame = { ext: 'webp', width: (bits & 0x3fff) + 1, height: ((bits >>> 14) & 0x3fff) + 1 };
    }
    at = data + size + (size & 1);
  }
  if (!frame || (canvas && (canvas.width !== frame.width || canvas.height !== frame.height))) throw bad();
  return frame;
}

/** The type and size by the bytes themselves; what the client says about them does not count. */
export function inspectImage(b: Uint8Array): ImageInfo {
  const v = new DataView(b.buffer, b.byteOffset, b.byteLength);
  let info: ImageInfo;
  if (b.length > 8 && ascii(b, 0, 8) === '\x89PNG\r\n\x1a\n') info = png(b, v);
  else if (b.length > 3 && b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) info = jpeg(b, v);
  else if (b.length > 12 && ascii(b, 0, 4) === 'RIFF' && ascii(b, 8, 4) === 'WEBP') info = webp(b, v);
  else throw bad('unsupported_image');
  if (info.width < 1 || info.height < 1 || info.width > MAX_SIDE || info.height > MAX_SIDE) throw bad('image_too_big');
  return info;
}
