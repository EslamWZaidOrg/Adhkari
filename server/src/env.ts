import type { Hasher } from './hasher';

export interface Env {
  DB: D1Database;
  MEDIA_KV: KVNamespace;
  /** Only when an R2 bucket is bound; see media_store.ts. */
  MEDIA_R2?: R2Bucket;
  ASSETS: Fetcher;
  HASHER: DurableObjectNamespace<Hasher>;
  SETUP_TOKEN?: string;
  /** The key file of a Google service account, as JSON, for push. Without it nothing is pushed. */
  FCM_SERVICE_ACCOUNT?: string;
  MAX_STORAGE_BYTES?: string;
}

export interface Admin {
  id: number;
  username: string;
  /** A reviewer only works on content and reviews it. */
  role: Role;
}

export type Role = 'admin' | 'reviewer';
