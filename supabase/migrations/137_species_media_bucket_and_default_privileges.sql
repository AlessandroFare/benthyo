-- 137_species_media_bucket_and_default_privileges.sql
--
-- 1. The `species-media` bucket (where every species photo is mirrored) was
--    created only by the ETL script, never in a migration, so a fresh database
--    or the CI stack has no bucket and no policy. Declare it here, idempotently.
-- 2. Supabase grants EXECUTE on a new function to PUBLIC (and anon) by default,
--    which is how so many SECURITY DEFINER functions ended up anon-callable
--    (migration 121/129 revoked them one by one, and every new one was born
--    exposed again). Fix the default so a new function must be granted on
--    purpose.

-- ---------------------------------------------------------------------------
-- 1. species-media bucket + public read.
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'species-media', 'species-media', true, 5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists species_media_public_read on storage.objects;
create policy species_media_public_read on storage.objects
  for select using (bucket_id = 'species-media');

-- ---------------------------------------------------------------------------
-- 2. New functions must be granted explicitly, not born anon-executable.
-- ---------------------------------------------------------------------------
alter default privileges in schema public revoke execute on functions from public, anon;
