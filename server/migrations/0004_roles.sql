-- An admin runs the library. A reviewer only works on content and reviews it.
ALTER TABLE admins ADD COLUMN role TEXT NOT NULL DEFAULT 'admin' CHECK (role IN ('admin', 'reviewer'));
