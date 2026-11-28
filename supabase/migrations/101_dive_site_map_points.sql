-- 101_dive_site_map_points.sql
--
-- The Explore chart needs every curated site as a point, not the PostgREST
-- row cap (1000). This RPC reuses `filtered_dive_sites` (migration 099) for
-- the filter logic and aggregates the result into one jsonb array, which
-- PostgREST returns as a single row and therefore never truncates.
--
-- Response: [{ "id", "name", "lat", "lng", "site_type", "depth_max" }, ...]

create or replace function public.dive_site_map_points(
  p_country text default null,
  p_region text default null,
  p_difficulty text default null,
  p_site_type text default null,
  p_access_type text default null,
  p_min_depth int default null,
  p_max_depth int default null,
  p_verified_only boolean default false,
  p_query text default null,
  p_critter_group uuid default null
) returns jsonb
language sql
stable
set search_path = public
as $$
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', d.id,
        'name', d.name,
        'lat', st_y(d.location::geometry),
        'lng', st_x(d.location::geometry),
        'site_type', d.site_type,
        'depth_max', d.depth_max
      )
    ),
    '[]'::jsonb
  )
  from public.filtered_dive_sites(
    p_country => p_country,
    p_region => p_region,
    p_difficulty => p_difficulty,
    p_site_type => p_site_type,
    p_access_type => p_access_type,
    p_min_depth => p_min_depth,
    p_max_depth => p_max_depth,
    p_verified_only => p_verified_only,
    p_query => p_query,
    p_critter_group => p_critter_group,
    p_sort => 'name',
    -- Above the whole curated catalogue (36.7k) so nothing is dropped.
    p_limit => 1000000
  ) d
  where d.location is not null
    and d.deleted_at is null;
$$;

grant execute on function public.dive_site_map_points(
  text, text, text, text, text, int, int, boolean, text, uuid
) to anon, authenticated;