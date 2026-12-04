-- 146_chart_dive_sites_only.sql
--
-- The Explore chart used to plot 50,110 points, including 13,418
-- `wreck_registry` rows. Those are a wreck registry (Wikidata items, EMODnet
-- charted wrecks), not dive sites: the site list already filters them out, only
-- the chart showed them, and they were 27% of the 2.3 MB answer every device
-- downloaded on a cold catalogue. The count on the chart also disagreed with
-- the list for the same reason.
--
-- Decision: the default chart plots dive sites only. Wreck-registry rows stay
-- in `dive_sites` (their coordinates, depth and history are real) for a future
-- wreck layer or detail page; they are not in the default catalogue.
-- Re-adding them later means a separate points function, not undoing this.

create or replace function public.dive_site_catalog_version()
returns text
language sql
stable
set search_path = public
as $$
  select count(*)::text || ':' || coalesce(max(d.updated_at)::text, '')
  from public.dive_sites d
  where d.site_status = 'dive_site'
    and length(btrim(coalesce(d.name, ''))) > 1
    and lower(btrim(coalesce(d.name, ''))) <> 'inland'
    and d.location is not null
    and d.deleted_at is null;
$$;

comment on function public.dive_site_catalog_version IS
  'Cheap fingerprint of the chart catalogue: row count and newest update. A '
  'cached map answer is re-downloaded only when this string changes.';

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
    where d.site_status = 'dive_site'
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
  'device-side search on the Explore chart. Wreck-registry rows are excluded.';

grant execute on function public.dive_site_map_points_all(
  text, text, text, text, text, int, int, boolean, text, uuid
) to anon, authenticated;
