-- 148_wreck_registry_classification.sql
--
-- The Wikidata import writes every category it queries as `site_status =
-- 'wreck_registry'`, but the category list mixes shipwrecks with reefs
-- (Q184358, 6,037 rows), coral reefs (Q11292), cenotes (Q334743, Q7180402)
-- and seamounts (Q503269). The result: the "wreck registry" is ~50% not
-- wrecks, and the landing copy calls 13,418 rows "registry wrecks" when only
-- about 6,710 are.
--
-- This migration does not move rows between tables. It:
--   1. labels every registry row with `metadata.registry_kind`
--      (wreck / reef / cave / pinnacle / unknown),
--   2. flags the ones that duplicate a curated dive site (within 300 m) so a
--      wreck layer never shows two pins for the same wreck,
--   3. copies the Wikidata identity onto the curated dive site it matches
--      (`metadata.wreck`), so the app can show a wreck's registry facts on the
--      site the diver already opens,
--   4. exposes a clean, off-by-default wreck layer: points + version + nearby.
--
-- The reef / cave / seamount rows stay in `dive_sites` untouched: they are
-- real features, but curated-chart material is a product call, not this fix.

-- 1. registry_kind ----------------------------------------------------------
update public.dive_sites
set metadata = metadata || jsonb_build_object(
  'registry_kind',
  case
    when metadata->>'source' = 'emodnet_wrecks' then 'wreck'
    when metadata->>'wikidata_class' = 'Q852190' then 'wreck'
    when metadata->>'wikidata_class' in ('Q11292', 'Q184358') then 'reef'
    when metadata->>'wikidata_class' in ('Q334743', 'Q7180402') then 'cave'
    when metadata->>'wikidata_class' = 'Q503269' then 'pinnacle'
    else 'unknown'
  end
)
where site_status = 'wreck_registry'
  and deleted_at is null
  and not (metadata ? 'registry_kind');

-- 2. duplicates of a curated dive site --------------------------------------
update public.dive_sites w
set metadata = w.metadata || jsonb_build_object('duplicate_of', d.id)
from public.dive_sites d
where w.site_status = 'wreck_registry'
  and w.deleted_at is null
  and w.location is not null
  and not (w.metadata ? 'duplicate_of')
  and d.site_status = 'dive_site'
  and d.deleted_at is null
  and d.location is not null
  and st_dwithin(w.location, d.location, 300);

-- 3. registry facts on the curated wreck ------------------------------------
update public.dive_sites d
set metadata = d.metadata || jsonb_build_object(
  'wreck',
  jsonb_build_object(
    'wikidata_id', w.metadata->>'wikidata_id',
    'wikidata_class', w.metadata->>'wikidata_class',
    'source', w.metadata->>'source',
    'registry_id', w.id
  )
)
from public.dive_sites w
where w.site_status = 'wreck_registry'
  and w.metadata->>'registry_kind' = 'wreck'
  and w.deleted_at is null
  and w.location is not null
  and d.site_status = 'dive_site'
  and d.deleted_at is null
  and d.location is not null
  and not (d.metadata ? 'wreck')
  and st_dwithin(d.location, w.location, 300);

-- 4. the wreck layer --------------------------------------------------------
create or replace function public.wreck_catalog_version()
returns text
language sql
stable
set search_path = public
as $$
  select count(*)::text || ':' || coalesce(max(d.updated_at)::text, '')
  from public.dive_sites d
  where d.site_status = 'wreck_registry'
    and d.deleted_at is null
    and d.location is not null
    and d.metadata->>'registry_kind' = 'wreck'
    and not (d.metadata ? 'duplicate_of');
$$;

comment on function public.wreck_catalog_version() IS
  'Cheap fingerprint of the wreck layer: row count and newest update.';

create or replace function public.wreck_map_points()
returns jsonb
language sql
stable
set search_path = public
as $$
  with wrecks as (
    select
      st_y(d.location::geometry) as lat,
      st_x(d.location::geometry) as lng,
      d.id,
      btrim(d.name) as name,
      d.depth_max,
      d.country_code,
      d.region
    from public.dive_sites d
    where d.site_status = 'wreck_registry'
      and d.deleted_at is null
      and d.location is not null
      and length(btrim(coalesce(d.name, ''))) > 1
      and d.metadata->>'registry_kind' = 'wreck'
      and not (d.metadata ? 'duplicate_of')
  )
  select jsonb_build_object(
    'version', public.wreck_catalog_version(),
    'total', (select count(*)::int from wrecks),
    'points', coalesce(
      (
        select jsonb_agg(
          jsonb_build_array(w.lat, w.lng, w.id, w.name, w.depth_max, w.country_code, w.region)
        )
        from wrecks w
      ),
      '[]'::jsonb
    )
  );
$$;

comment on function public.wreck_map_points() IS
  'The off-by-default wreck layer: [lat, lng, id, name, depth_max, country_code, '
  'region] for real wrecks (Wikidata shipwrecks and EMODnet charted wrecks) that '
  'do not duplicate a curated dive site, plus the layer version.';

create or replace function public.wreck_registry_nearby(
  p_site_id uuid,
  p_radius_m int default 5000
)
returns jsonb
language sql
stable
set search_path = public
as $$
  with site as (
    select location from public.dive_sites where id = p_site_id and deleted_at is null
  )
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'id', w.id,
        'name', btrim(w.name),
        'distance_m', round(st_distance(w.location, s.location)::numeric)::int,
        'depth_max', w.depth_max,
        'country_code', w.country_code,
        'source', w.metadata->>'source',
        'wikidata_id', w.metadata->>'wikidata_id'
      )
      order by st_distance(w.location, s.location)
    ),
    '[]'::jsonb
  )
  from site s
  join public.dive_sites w
    on w.site_status = 'wreck_registry'
   and w.deleted_at is null
   and w.location is not null
   and w.metadata->>'registry_kind' = 'wreck'
   and st_dwithin(w.location, s.location, p_radius_m)
  where w.id <> p_site_id;
$$;

comment on function public.wreck_registry_nearby(uuid, int) IS
  'Wrecks of the registry within p_radius_m of a dive site, nearest first, for '
  'the "wrecks nearby" section on a site page.';

grant execute on function public.wreck_map_points() to anon, authenticated;
grant execute on function public.wreck_catalog_version() to anon, authenticated;
grant execute on function public.wreck_registry_nearby(uuid, int) to anon, authenticated;