import type { Hasher } from './hasher';

export interface Env {
  DB: D1Database;
  MEDIA: R2Bucket;
  ASSETS: Fetcher;
  HASHER: DurableObjectNamespace<Hasher>;
  SETUP_TOKEN?: string;
  MAX_STORAGE_BYTES?: string;
}

export interface Admin {
  id: number;
  username: string;
}
