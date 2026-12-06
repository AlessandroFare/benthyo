-- 154_operator_media_private_storage.sql
--
-- The first Apify run stored Google CDN links in operator_media. Those are
-- temporary hotlinks and would break (and are not ours to serve). Mirror the
-- files into a private bucket instead and keep the source URL for audit:
-- `path` is the storage object, `url` the original.
--
-- Also revoke the anon grant: these rows are for the claim/operator area only.

alter table public.operator_media
  add column if not exists path text;

revoke all on public.operator_media from anon;

comment on column public.operator_media.path is
  'Object path in the private operator-media bucket; sign it at read time. NULL when the mirror failed and only the source url is known.';