-- 145_map_cache_and_operator_points.sql
--
-- Three changes, all for the Explore chart's loading cost:
--
--  * dive_site_map_points_all carries the region as a seventh element. The
--    chart already holds the whole catalogue, so a settled search can now be
--    filtered on the device instead of downloading the 2.2 MB answer again on
--    every keystroke. The region is only there because the server-side search
--    also matched it; dropping it would silently change what a search finds.
--
--  * the same answer carries a catalogue version (count + newest updated_at).
--    A client that already has the answer compares the version and skips the
--    download when nothing changed. The version is read before the points, in
--    the same statement, so a cache can never be marked newer than its rows.
--
--  * operator_map_points() returns every centre pin in one answer. The client
--    used to page 1,000 rows at a time, eight sequential round trips for 7,894
--    centres, to keep only lat/lng/id/name.

create or replace function public.dive_site_catalog_version()
returns text
language sql
stable
set search_path = public
as $$
  select count(*)::text || ':' || coalesce(max(d.updated_at)::text, '')
  from public.dive_sites d
  where d.site_status in ('dive_site', 'wreck_registry')
    and length(btrim(coalesce(d.name, ''))) > 1
    and lower(btrim(coalesce(d.name, ''))) <> 'inland'
    and d.location is not null
    and d.deleted_at is null;
$$;

comment on function public.dive_site_catalog_version IS
  'Cheap fingerprint of the chart catalogue: row count and newest update. A '
  'cached map answer is re-downloaded only when this string changes.';

grant execute on function public.dive_site_catalog_version() to anon, authenticated;

create or replace function public.dive_site_map_points_all(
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
  with filtered as (
    select
      st_y(d.location::geometry) as lat,
      st_x(d.location::geometry) as lng,
      d.id,
      d.site_type::text as site_type,
      d.depth_max,
      btrim(d.name) as name,
      d.region
    from public.dive_sites d
    where d.site_status in ('dive_site', 'wreck_registry')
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
  )
  select jsonb_build_object(
    'version', public.dive_site_catalog_version(),
    'total', (select count(*)::int from filtered),
    'points', coalesce(
      (
        select jsonb_agg(
          jsonb_build_array(
            f.lat, f.lng, f.id, f.site_type, f.depth_max, f.name, f.region
          )
        )
        from filtered f
      ),
      '[]'::jsonb
    )
  );
$$;

comment on function public.dive_site_map_points_all IS
  'Every filtered dive-site point as [lat, lng, id, site_type, depth_max, '
  'name, region], plus the catalogue version, for device-side clustering and '
  'device-side search on the Explore chart.';

grant execute on function public.dive_site_map_points_all(
  text, text, text, text, text, int, int, boolean, text, uuid
) to anon, authenticated;

create or replace function public.operator_map_points()
returns jsonb
language sql
stable
set search_path = public
as $$
  with pts as (
    select
      st_y(o.location::geometry) as lat,
      st_x(o.location::geometry) as lng,
      o.id,
      btrim(o.name) as name
    from public.operators o
    where o.deleted_at is null
      and o.location is not null
      and length(btrim(coalesce(o.name, ''))) > 0
  )
  select jsonb_build_object(
    'total', (select count(*)::int from pts),
    'points', coalesce(
      (select jsonb_agg(jsonb_build_array(lat, lng, id, name)) from pts),
      '[]'::jsonb
    )
  );
$$;

comment on function public.operator_map_points IS
  'Every centre with coordinates as [lat, lng, id, name], one answer for the '
  'Explore chart centres layer.';

grant execute on function public.operator_map_points() to anon, authenticated;
