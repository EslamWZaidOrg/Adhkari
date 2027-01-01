-- Only adds: released apps and the rows of before stay as they are.

-- Which version of the app was installed or opened, and where that copy came from: daily totals,
-- nothing that tells one phone from another. '' is a version of 1.10.1 or older, which never says it.
CREATE TABLE phones (
  day TEXT NOT NULL,     -- in Africa/Cairo, as in counts
  kind TEXT NOT NULL CHECK (kind IN ('install', 'open')),
  version TEXT NOT NULL, -- '', 'other' past the limit of a day, or "2.0.0"
  source TEXT NOT NULL,  -- '', play, apk, other, appstore, testflight, unknown
  count INTEGER NOT NULL,
  PRIMARY KEY (day, kind, version, source)
) WITHOUT ROWID;

-- The one notification that tells of items of the library. An item names it, so that it is never
-- told of twice.
CREATE TABLE item_pushes (
  id TEXT PRIMARY KEY,
  text TEXT NOT NULL,
  state TEXT NOT NULL CHECK (state IN ('waiting', 'sending', 'sent', 'failed', 'off')),
  push_at TEXT,          -- when it was last sent or tried
  push_error TEXT NOT NULL DEFAULT '',
  created_at TEXT NOT NULL,
  created_by TEXT NOT NULL
);
ALTER TABLE items ADD COLUMN push_id TEXT;
CREATE INDEX items_push ON items (push_id) WHERE push_id IS NOT NULL;
