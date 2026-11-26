-- Migration 070: photos and video on dive logs.
--
-- R2 public URLs in display order. Owner-only access comes from the existing
-- dive_logs RLS policies. A dive log edited through the app updates other
-- columns only, so media is never wiped by an unrelated edit.
ALTER TABLE dive_logs
  ADD COLUMN IF NOT EXISTS media_urls TEXT[] NOT NULL DEFAULT '{}';

COMMENT ON COLUMN dive_logs.media_urls IS
  'R2 public URLs (photos or video posters) for this dive, in display order';
