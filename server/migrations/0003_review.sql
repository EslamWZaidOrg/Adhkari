-- The review of the app's own content. The sheets come from tool/export_review.dart and go back to
-- tool/import_review.dart: nothing here reaches the app or the public library.
CREATE TABLE review_rows (
  sheet TEXT NOT NULL CHECK (sheet IN ('adhkar', 'translation')),
  id TEXT NOT NULL,
  ord INTEGER NOT NULL,                  -- the row in the sheet
  data TEXT NOT NULL,                    -- the row as exported, {column: value}
  hash TEXT NOT NULL,                    -- the sheet's fingerprint of the content
  level TEXT NOT NULL DEFAULT '',        -- triage hint: '', 'A' or 'B'
  note TEXT NOT NULL DEFAULT '',         -- triage hint text
  decision TEXT NOT NULL DEFAULT '',     -- the reviewer's: '', معتمد, مرفوض, يحتاج تعديل
  reviewer TEXT NOT NULL DEFAULT '',
  input TEXT NOT NULL DEFAULT '{}',      -- the columns the reviewer filled in
  version INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT,
  updated_by TEXT NOT NULL DEFAULT '',
  PRIMARY KEY (sheet, id)
);
CREATE INDEX review_order ON review_rows (sheet, ord);
