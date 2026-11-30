-- 119_map_points_name.sql
--
-- The Explore chart drew every lone dive site as a bare speck: the point rows
-- carried no name, so only centres (loaded from operators) showed a label.
-- The name travels with the point now, which costs ~680 KB on a 4.1 MB answer
-- before compression and is the whole difference between a dot and a place.
--
-- Same signature, so the migration replaces the function in place. The name is
-- the last element, so an older client reading [0..4] still works.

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
      btrim(d.name) as name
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
    'total', (select count(*)::int from filtered),
    'points', coalesce(
      (
        select jsonb_agg(
          jsonb_build_array(f.lat, f.lng, f.id, f.site_type, f.depth_max, f.name)
        )
        from filtered f
      ),
      '[]'::jsonb
    )
  );
$$;

comment on function public.dive_site_map_points_all IS
  'Every filtered dive-site point as [lat, lng, id, site_type, depth_max, name], '
  'for device-side clustering on the Explore chart.';

grant execute on function public.dive_site_map_points_all(
  text, text, text, text, text, int, int, boolean, text, uuid
) to anon, authenticated;