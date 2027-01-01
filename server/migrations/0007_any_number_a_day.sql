-- The owner decides how many notifications to send: there is no longer one a day.
-- notify_day stays, for old rows, backups and restores.
DROP INDEX IF EXISTS messages_notify_day;
