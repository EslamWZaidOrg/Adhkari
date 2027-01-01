-- Version 2, round 2. Only adds: released apps and the rows of before stay as they are.

-- The place of an item in the list (published_at until an admin moves it), and when a draft is to
-- be published by itself.
ALTER TABLE items ADD COLUMN order_at TEXT;
ALTER TABLE items ADD COLUMN publish_at TEXT;
CREATE INDEX items_scheduled ON items (publish_at) WHERE publish_at IS NOT NULL;

-- What people send from the app, and what they report, until an admin decides. Nothing here says
-- who sent it. A decided row keeps only its id, its state and why.
CREATE TABLE submissions (
  id TEXT PRIMARY KEY,
  kind TEXT NOT NULL CHECK (kind IN ('text', 'image', 'report')),
  type TEXT NOT NULL DEFAULT '' CHECK (type IN ('', 'hadith', 'dua', 'saying')),
  title TEXT NOT NULL DEFAULT '',
  body TEXT NOT NULL DEFAULT '',   -- the words, or the note of a report
  source TEXT NOT NULL DEFAULT '',
  name TEXT NOT NULL DEFAULT '',   -- only when the sender wants to be named
  image TEXT REFERENCES media(name),
  item_id TEXT,                    -- what was reported, or what an approval made
  reason TEXT NOT NULL DEFAULT '', -- why it was reported, or why it was not accepted
  state TEXT NOT NULL DEFAULT 'pending' CHECK (state IN ('pending', 'approved', 'rejected')),
  created_at TEXT NOT NULL,
  decided_at TEXT,
  decided_by TEXT NOT NULL DEFAULT ''
);
CREATE INDEX submissions_queue ON submissions (state, created_at);
CREATE INDEX submissions_image ON submissions (image);

-- Tries to send, by a keyed hash of the network address. Kept one day; never beside a submission.
CREATE TABLE submit_attempts (key TEXT NOT NULL, at INTEGER NOT NULL);
CREATE INDEX submit_attempts_key ON submit_attempts (key, at);

-- Messages: what a send did not reach, and how often each was sent and tried.
ALTER TABLE messages ADD COLUMN push_failed TEXT NOT NULL DEFAULT '';
ALTER TABLE messages ADD COLUMN sends INTEGER NOT NULL DEFAULT 0;
ALTER TABLE messages ADD COLUMN tests INTEGER NOT NULL DEFAULT 0;
UPDATE messages SET sends = 1 WHERE push_state = 'sent';
