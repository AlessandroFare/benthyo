-- 074_dive_media_storage.sql
-- The R2 presign endpoint lives on the API (api.benthyo.com), which is not
-- deployed, so device uploads had nowhere to go. This bucket is the fallback
-- the app writes to when the presign request fails, and it is where dive
-- videos live either way.
--
-- Photos and videos are public read (a dive log photo has no secret in it),
-- and a diver may only write under their own `{user_id}/` prefix.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'dive-media',
  'dive-media',
  true,
  52428800,
  array[
    'image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif',
    'video/mp4', 'video/quicktime', 'video/webm'
  ]
)
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists dive_media_public_read on storage.objects;
create policy dive_media_public_read on storage.objects
  for select using (bucket_id = 'dive-media');

drop policy if exists dive_media_own_insert on storage.objects;
create policy dive_media_own_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'dive-media'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists dive_media_own_update on storage.objects;
create policy dive_media_own_update on storage.objects
  for update to authenticated
  using (
    bucket_id = 'dive-media'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists dive_media_own_delete on storage.objects;
create policy dive_media_own_delete on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'dive-media'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
