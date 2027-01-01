// Pictures are redrawn in the browser before they leave it. That makes them WebP (JPEG where the
// browser cannot), of a sensible size, and drops EXIF with the place and the camera.

export const RATIOS = { none: null, '916': 9 / 16, '11': 1 };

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

/** The free store is small, so pictures aim for these sizes. */
export const TARGET = { image: 400_000, thumb: 60_000 };

export async function toFile(canvas, quality) {
  const blob = await toBlob(canvas, 'image/webp', quality);
  return blob.type === 'image/webp' ? blob : stripJpeg(await toBlob(canvas, 'image/jpeg', quality));
}

/** Lowers the quality a little, then the size, until the file is at most [target] bytes. */
async function encode(canvas, target) {
  let current = canvas;
  for (;;) {
    let blob;
    for (const quality of [0.86, 0.78, 0.7, 0.62]) {
      blob = await toFile(current, quality);
      if (blob.size <= target) return blob;
    }
    // Text in a picture suffers more from low quality than from fewer pixels.
    if (Math.max(current.width, current.height) <= 320) return blob;
    const [w, h] = [Math.round(current.width * 0.85), Math.round(current.height * 0.85)];
    current = draw(current, { x: 0, y: 0, w: current.width, h: current.height }, w, h);
  }
}

/** The picture (longer side up to 1920) and its thumbnail (up to 480 wide). */
export async function process(bitmap, ratio, shift) {
  const rect = cropRect(bitmap, ratio, shift);
  const fit = (scale) => [Math.max(1, Math.round(rect.w * scale)), Math.max(1, Math.round(rect.h * scale))];
  const image = draw(bitmap, rect, ...fit(Math.min(1, 1920 / Math.max(rect.w, rect.h))));
  const thumb = draw(bitmap, rect, ...fit(Math.min(1, 480 / rect.w, 960 / rect.h)));
  return { image: await encode(image, TARGET.image), thumb: await encode(thumb, TARGET.thumb) };
}

export { draw };
