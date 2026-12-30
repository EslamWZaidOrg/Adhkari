-- Anonymous usage counts: daily totals only. Nothing here tells one phone from another.
CREATE TABLE counts (
  day TEXT NOT NULL,  -- the server's day in Africa/Cairo, YYYY-MM-DD
  kind TEXT NOT NULL CHECK (kind IN ('install', 'open', 'share')),
  item TEXT NOT NULL, -- what was shared; '' for install and open
  count INTEGER NOT NULL,
  PRIMARY KEY (day, kind, item)
) WITHOUT ROWID;
