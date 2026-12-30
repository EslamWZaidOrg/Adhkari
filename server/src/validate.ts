import { HttpError, sha256 } from './http';

export const LIMITS = { title: 120, summary: 300, source: 500, reviewedBy: 100, sourceUrl: 500, block: 4000, blocks: 200 };
/** A D1 row holds 2 MB; this leaves room for the other columns. */
export const MAX_BODY_BYTES = 1_900_000;
export const BLOCK_TYPES = ['h', 'p', 'quote', 'li'] as const;
export const MEDIA_NAME = /^[0-9a-f]{64}\.(webp|jpg|png)$/;

export interface Block {
  t: (typeof BLOCK_TYPES)[number];
  text: string;
  source?: string;
}

export interface Content {
  category: string | null;
  title: string;
  summary: string;
  source: string;
  sourceUrl: string | null;
  reviewedBy: string;
  religious: boolean;
  image: string | null;
  thumb: string | null;
  body: Block[];
}

const invalid = (field: string, code = 'invalid') => new HttpError(422, code, { field });

/** Text is kept as typed: only line ends are unified. Nothing here may correct what was written. */
function text(value: unknown, field: string, max: number): string {
  if (value === undefined || value === null) return '';
  if (typeof value !== 'string') throw invalid(field);
  const s = value.replace(/\r\n?/g, '\n');
  if (/[\u0000-\u0008\u000b-\u001f\u007f]/.test(s)) throw invalid(field);
  if (s.length > max) throw invalid(field, 'too_long');
  return s;
}

const line = (value: unknown, field: string, max: number) => text(value, field, max).trim();

export function mediaName(value: unknown, field: string): string | null {
  if (value === null || value === undefined || value === '') return null;
  if (typeof value !== 'string' || !MEDIA_NAME.test(value)) throw invalid(field);
  return value;
}

export function parseContent(input: Record<string, unknown>, type: 'image' | 'article'): Content {
  const sourceUrl = line(input.sourceUrl, 'sourceUrl', LIMITS.sourceUrl) || null;
  if (sourceUrl) {
    let url: URL | null = null;
    try {
      url = new URL(sourceUrl);
    } catch {
      // checked below
    }
    if (url?.protocol !== 'https:') throw invalid('sourceUrl', 'https_only');
  }
  const category = input.category === null || input.category === undefined ? null : input.category;
  if (category !== null && (typeof category !== 'string' || category.length > 40)) throw invalid('category');
  const blocks = input.body ?? [];
  if (!Array.isArray(blocks)) throw invalid('body');
  if (blocks.length > LIMITS.blocks) throw invalid('body', 'too_many_blocks');
  const body = type === 'article'
    ? blocks.map((b: unknown): Block => {
        const block = b as Record<string, unknown>;
        if (typeof block !== 'object' || block === null || !BLOCK_TYPES.includes(block.t as Block['t'])) {
          throw invalid('body');
        }
        const out: Block = { t: block.t as Block['t'], text: text(block.text, 'body', LIMITS.block) };
        const source = block.t === 'quote' ? line(block.source, 'body', LIMITS.source) : '';
        if (source) out.source = source;
        return out;
      })
    : [];
  if (new TextEncoder().encode(JSON.stringify(body)).length > MAX_BODY_BYTES) throw invalid('body', 'too_long');
  return {
    category: category || null,
    title: line(input.title, 'title', LIMITS.title),
    summary: line(input.summary, 'summary', LIMITS.summary),
    source: line(input.source, 'source', LIMITS.source),
    sourceUrl,
    reviewedBy: line(input.reviewedBy, 'reviewedBy', LIMITS.reviewedBy),
    // Unless told otherwise, an item is taken to hold religious text. The two marks of
    // Quran brackets and the honorific ligature say so whatever the box says.
    religious: input.religious !== false || /[\ufd3e\ufd3f\ufdfa\ufdfb]/.test(JSON.stringify(input)),
    image: mediaName(input.image, 'image'),
    thumb: mediaName(input.thumb, 'thumb'),
    body,
  };
}

/** What the tick "I checked the text against its source" stands for. */
export function contentHash(c: Content): Promise<string> {
  return sha256(JSON.stringify([c.title, c.summary, c.source, c.sourceUrl, c.reviewedBy, c.religious, c.image, c.body]));
}

/** What still keeps an item from being published; empty when nothing does. */
export function missingToPublish(type: string, c: Content, reviewed: boolean): string[] {
  const missing: string[] = [];
  if (!c.title) missing.push('title');
  if (type === 'image' && (!c.image || !c.thumb)) missing.push('image');
  if (type === 'article') {
    if (!c.body.some((b) => b.text.trim())) missing.push('body');
    if (c.image && !c.thumb) missing.push('image');
  }
  if (c.religious) {
    if (!c.source) missing.push('source');
    if (!c.reviewedBy) missing.push('reviewedBy');
    if (!reviewed) missing.push('review');
  }
  return missing;
}

/** For search only: harakat off, the shapes of alef, ya and ta marbuta made one. */
export function searchable(value: string): string {
  return value
    .toLowerCase()
    .replace(/[\u064b-\u065f\u0670\u06d6-\u06ed\u0640]/g, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه');
}
