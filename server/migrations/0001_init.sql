CREATE TABLE meta (k TEXT PRIMARY KEY, v TEXT NOT NULL);

CREATE TABLE admins (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  username TEXT NOT NULL UNIQUE COLLATE NOCASE,
  pass_hash TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE sessions (
  token_hash TEXT PRIMARY KEY,
  admin_id INTEGER NOT NULL REFERENCES admins(id) ON DELETE CASCADE,
  expires_at TEXT NOT NULL
);

-- Login attempts. Keys are keyed hashes; no address or name is stored.
CREATE TABLE attempts (key TEXT NOT NULL, at INTEGER NOT NULL);
CREATE INDEX attempts_key ON attempts (key, at);

CREATE TABLE categories (
  id TEXT PRIMARY KEY,
  name_ar TEXT NOT NULL,
  name_en TEXT NOT NULL,
  sort INTEGER NOT NULL
);

CREATE TABLE media (
  name TEXT PRIMARY KEY, -- <sha256>.<webp|jpg|png>, also the R2 key
  width INTEGER NOT NULL,
  height INTEGER NOT NULL,
  bytes INTEGER NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE items (
  id TEXT PRIMARY KEY,
  type TEXT NOT NULL CHECK (type IN ('image', 'article')),
  category TEXT REFERENCES categories(id) ON DELETE SET NULL,
  title TEXT NOT NULL DEFAULT '',
  summary TEXT NOT NULL DEFAULT '',
  source TEXT NOT NULL DEFAULT '',
  source_url TEXT,
  reviewed_by TEXT NOT NULL DEFAULT '',
  religious INTEGER NOT NULL DEFAULT 1,
  review_hash TEXT, -- hash of the content the tick was given for
  image TEXT REFERENCES media(name),
  thumb TEXT REFERENCES media(name),
  body TEXT NOT NULL DEFAULT '[]',
  search TEXT NOT NULL DEFAULT '',
  state TEXT NOT NULL DEFAULT 'draft' CHECK (state IN ('draft', 'published', 'hidden')),
  pinned INTEGER NOT NULL DEFAULT 0,
  published_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  updated_by TEXT NOT NULL DEFAULT '',
  deleted_at TEXT
);
CREATE INDEX items_public ON items (state, deleted_at, pinned, published_at, id);
CREATE INDEX items_image ON items (image);
CREATE INDEX items_thumb ON items (thumb);
CREATE INDEX items_updated ON items (deleted_at, updated_at);
CREATE INDEX items_category ON items (category);

CREATE TABLE history (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  at TEXT NOT NULL,
  admin TEXT NOT NULL,
  action TEXT NOT NULL,
  item_id TEXT,
  title TEXT NOT NULL DEFAULT ''
);
