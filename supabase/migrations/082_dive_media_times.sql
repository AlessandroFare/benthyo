-- 082_dive_media_times.sql
-- Photos on the depth profile.
--
-- A dive's photos are usually added the day after, so nothing at upload knows
-- when they were taken. A diver can place a photo at a minute on the profile;
-- that offset (minutes from entry) is stored alongside the media URL at the
-- same index, so the chart draws it on the curve. NULL where the diver has not
-- placed it.
alter table public.dive_logs
  add column if not exists media_times integer[] not null default '{}';

comment on column public.dive_logs.media_times is
  'Minutes from entry for each media_urls entry, index-aligned; NULL where unplaced.';
