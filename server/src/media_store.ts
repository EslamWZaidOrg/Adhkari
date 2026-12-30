import type { Env } from './env';
import { HttpError } from './http';

/** Where the picture files live. Names are content hashes, so a file never changes. */
export interface MediaStore {
  put(name: string, bytes: Uint8Array<ArrayBuffer>, contentType: string): Promise<void>;
  /** Ask only for names the database knows: KV remembers "not there" for a while. */
  get(name: string): Promise<{ body: ReadableStream; size: number } | null>;
  delete(names: string[]): Promise<void>;
}

/** The default: free and without a payment card. 1 GB, 1,000 writes and 100,000 reads a day. */
function kvStore(kv: KVNamespace): MediaStore {
  return {
    async put(name, bytes, contentType) {
      try {
        await kv.put(name, bytes, { metadata: { type: contentType, size: bytes.length } });
      } catch (e) {
        if (/429|limit exceeded/i.test(String(e))) throw new HttpError(429, 'daily_limit');
        throw e;
      }
    },
    async get(name) {
      const { value, metadata } = await kv.getWithMetadata<{ size: number }>(name, 'stream');
      return value && metadata ? { body: value, size: metadata.size } : null;
    },
    async delete(names) {
      await Promise.all(names.map((n) => kv.delete(n)));
    },
  };
}

/** Optional, for an account with R2. Files written to KV before it was added are still found. */
function r2Store(bucket: R2Bucket, older: MediaStore): MediaStore {
  return {
    async put(name, bytes, contentType) {
      await bucket.put(name, bytes, { httpMetadata: { contentType } });
    },
    async get(name) {
      const object = await bucket.get(name);
      return object ? { body: object.body, size: object.size } : older.get(name);
    },
    async delete(names) {
      if (names.length) await bucket.delete(names);
      await older.delete(names);
    },
  };
}

export function mediaStore(env: Env): MediaStore {
  const kv = kvStore(env.MEDIA_KV);
  return env.MEDIA_R2 ? r2Store(env.MEDIA_R2, kv) : kv;
}
