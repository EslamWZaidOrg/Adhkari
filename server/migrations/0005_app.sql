-- What the owner tells the app: messages, shown as a card and for some also sent as a notification.
-- Switches, the Hijri correction and the newest versions are in `meta`.
CREATE TABLE messages (
  id TEXT PRIMARY KEY,
  kind TEXT NOT NULL CHECK (kind IN ('news', 'update', 'season')),
  title_ar TEXT NOT NULL,
  body_ar TEXT NOT NULL,
  title_en TEXT NOT NULL DEFAULT '',
  body_en TEXT NOT NULL DEFAULT '',
  platform TEXT NOT NULL CHECK (platform IN ('all', 'android', 'ios')),
  min_version TEXT NOT NULL DEFAULT '',
  max_version TEXT NOT NULL DEFAULT '',
  below_version TEXT NOT NULL DEFAULT '', -- only for versions lower than this one
  starts_at TEXT NOT NULL,
  ends_at TEXT NOT NULL,
  notify INTEGER NOT NULL DEFAULT 0,
  action_type TEXT NOT NULL DEFAULT '' CHECK (action_type IN ('', 'screen', 'item', 'store')),
  action_value TEXT NOT NULL DEFAULT '',
  religious INTEGER NOT NULL DEFAULT 1,
  source TEXT NOT NULL DEFAULT '',
  reviewed_by TEXT NOT NULL DEFAULT '',
  notify_at TEXT,  -- when it is first due as a notification
  notify_day TEXT, -- that day in Cairo: one notification a day
  -- '', pending, sending, sent (accepted by Google), failed, off (not set up), unsupported
  push_state TEXT NOT NULL DEFAULT '',
  push_at TEXT,
  push_error TEXT NOT NULL DEFAULT '',
  stopped_at TEXT,
  stopped_by TEXT NOT NULL DEFAULT '',
  created_at TEXT NOT NULL,
  created_by TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  updated_by TEXT NOT NULL
);
-- Rows without a notification have NULL here, and NULLs never clash.
CREATE UNIQUE INDEX messages_notify_day ON messages (notify_day);
CREATE INDEX messages_live ON messages (stopped_at, ends_at);
