// Pictures are redrawn in the browser before they leave it. That makes them WebP (JPEG where the
// browser cannot), of a sensible size, and drops EXIF with the place and the camera.

export const RATIOS = { none: null, '916': 9 / 16, '11': 1 };
const MAX_BYTES = 4 * 1024 * 1024;

export const decode = (file) => createImageBitmap(file, { imageOrientation: 'from-image' });

/** The part of [bitmap] that a shape keeps; [shift] 0..1 moves it along the longer side. */
export function cropRect(bitmap, ratio, shift = 0.5) {
  const { width: w, height: h } = bitmap;
  if (!ratio) return { x: 0, y: 0, w, h };
  if (w / h > ratio) {
    const cw = Math.round(h * ratio);
    return { x: Math.round((w - cw) * shift), y: 0, w: cw, h };
  }
  const ch = Math.round(w / ratio);
  return { x: 0, y: Math.round((h - ch) * shift), w, h: ch };
}

function draw(bitmap, rect, width, height) {
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const g = canvas.getContext('2d');
  g.fillStyle = '#fff';
  g.fillRect(0, 0, width, height);
  g.imageSmoothingQuality = 'high';
  g.drawImage(bitmap, rect.x, rect.y, rect.w, rect.h, 0, 0, width, height);
  return canvas;
}

const toBlob = (canvas, type, quality) => new Promise((resolve) => canvas.toBlob(resolve, type, quality));

/** Takes out APP1 (EXIF, XMP) segments; some browsers write one of their own. */
async function stripJpeg(blob) {
  const b = new Uint8Array(await blob.arrayBuffer());
  const parts = [b.subarray(0, 2)];
  let at = 2;
  while (at + 4 <= b.length && b[at] === 0xff && b[at + 1] !== 0xda) {
    const end = at + 2 + ((b[at + 2] << 8) | b[at + 3]);
    if (b[at + 1] !== 0xe1) parts.push(b.subarray(at, end));
    at = end;
  }
  parts.push(b.subarray(at));
  return new Blob(parts, { type: 'image/jpeg' });
}

async function encode(canvas) {
  for (const quality of [0.86, 0.76, 0.62, 0.45]) {
    let blob = await toBlob(canvas, 'image/webp', quality);
    if (blob.type !== 'image/webp') blob = await stripJpeg(await toBlob(canvas, 'image/jpeg', quality));
    if (blob.size <= MAX_BYTES) return blob;
  }
  throw Object.assign(new Error('too_large'), { code: 'too_large' });
}

/** The picture (longer side up to 2160) and its thumbnail (up to 480 wide). */
export async function process(bitmap, ratio, shift) {
  const rect = cropRect(bitmap, ratio, shift);
  const fit = (scale) => [Math.max(1, Math.round(rect.w * scale)), Math.max(1, Math.round(rect.h * scale))];
  const image = draw(bitmap, rect, ...fit(Math.min(1, 2160 / Math.max(rect.w, rect.h))));
  const thumb = draw(bitmap, rect, ...fit(Math.min(1, 480 / rect.w, 960 / rect.h)));
  return { image: await encode(image), thumb: await encode(thumb) };
}

export { draw };
