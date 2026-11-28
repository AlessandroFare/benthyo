-- 103_dive_site_map_points_viewport.sql
--
-- The Explore chart used to pull the whole curated catalogue in one jsonb
-- response (5.7 MB, 36,692 points) and cluster it on the device on every
-- frame; and it counted only `site_status = 'dive_site'`, so the chip read
-- "All 36,692" while the landing counts 36,690 curated dive sites plus 13,418
-- registry wrecks.
--
-- Two changes:
--   * the point set is now the landing's: both site statuses, named, located,
--     not deleted, so "All N" matches the landing's 50,108;
--   * the function answers per viewport and zoom - grid cells while zoomed
--     out, the points themselves from zoom 9 on, plus the filtered total for
--     the chip. A viewport-sized answer is a few hundred rows, not 36k.
--
-- Cell size is 64 screen px = a quarter of a tile = 90 / 2^zoom degrees, the
-- same bucket the chart used to build on the device, so the bubbles read the
-- same.

drop function if exists public.dive_site_map_points(
  text, text, text, text, text, int, int, boolean, text, uuid
);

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
  p_critter_group uuid default null,
  p_zoom int default 3,
  p_south double precision default -85,
  p_north double precision default 85,
  p_west double precision default -180,
  p_east double precision default 180,
  p_limit int default 4000
) returns jsonb
language sql
stable
set search_path = public
as $$
  with filtered as (
    select
      d.id,
      d.name,
      d.site_type,
      d.depth_max,
      st_y(d.location::geometry) as lat,
      st_x(d.location::geometry) as lng
    from public.dive_sites d
    where d.site_status in ('dive_site', 'wreck_registry')
      -- Same quality gate as the landing export (explore-data.mjs): an open
      -- import left one-letter names and "inland" stubs that put dots in the
      -- wrong place.
      and length(btrim(coalesce(d.name, ''))) > 1
      and lower(btrim(coalesce(d.name, ''))) <> 'inland'
      and d.location is not null
      and d.deleted_at is null
      and (p_country is null or d.country_code = p_country)
      and (p_region is null or p_region = ''
           or d.region ilike '%' || p_region || '%')
      and (p_difficulty is null or d.difficulty = p_difficulty::site_difficulty)
      and (p_site_type is null or d.site_type = p_site_type::site_type)
      and (p_access_type is null or d.access_type = p_access_type::access_type)
      and (p_min_depth is null or d.depth_max >= p_min_depth)
      and (p_max_depth is null or d.depth_min <= p_max_depth)
      and (not p_verified_only or d.verified)
      and (p_query is null or p_query = ''
           or d.name ilike '%' || p_query || '%'
           or d.region ilike '%' || p_query || '%')
      and (p_critter_group is null or exists (
             select 1
             from public.species_dive_site_stats st
             join public.species s on s.id = st.species_id
             where st.dive_site_id = d.id
               and st.sighting_count > 0
               and s.deleted_at is null
               and s.critter_group_id = p_critter_group))
  ),
  cells as (
    select
      count(*)::int as count,
      (array_agg(f.id order by f.id))[1] as id,
      (array_agg(f.name order by f.id))[1] as name,
      (array_agg(f.site_type order by f.id))[1] as site_type,
      max(f.depth_max) as depth_max,
      round(avg(f.lat)::numeric, 5)::double precision as lat,
      round(avg(f.lng)::numeric, 5)::double precision as lng
    from filtered f
    where f.lat between p_south and p_north
      and (
        (p_west <= p_east and f.lng between p_west and p_east)
        or (p_west > p_east and (f.lng >= p_west or f.lng <= p_east))
      )
    group by
      case
        -- From zoom 9 on the grid is finer than the bubbles, so hand back the
        -- points themselves (the client still merges ones that overlap).
        when p_zoom >= 9 then f.id::text
        else floor(f.lat / (90.0 / power(2, greatest(least(p_zoom, 9), 0))))::text
             || ':' ||
             floor(f.lng / (90.0 / power(2, greatest(least(p_zoom, 9), 0))))::text
      end
  )
  select jsonb_build_object(
    -- The chip counts the whole filtered set, not the viewport.
    'total', (select count(*)::int from filtered),
    'points', coalesce(
      (
        select jsonb_agg(
          jsonb_build_object(
            'id', c.id,
            'name', c.name,
            'lat', c.lat,
            'lng', c.lng,
            'site_type', c.site_type,
            'depth_max', c.depth_max,
            'count', c.count
          )
        )
        from (
          select *
          from cells
          order by count desc, id
          limit greatest(p_limit, 1)
        ) c
      ),
      '[]'::jsonb
    )
  );
$$;

comment on function public.dive_site_map_points IS
  'Explore chart points for one viewport/zoom: grid cells while zoomed out, '
  'the points themselves from zoom 9, plus the filtered total.';

grant execute on function public.dive_site_map_points(
  text, text, text, text, text, int, int, boolean, text, uuid,
  int, double precision, double precision, double precision, double precision,
  int
) to anon, authenticated;
