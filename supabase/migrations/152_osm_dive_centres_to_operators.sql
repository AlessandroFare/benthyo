-- 152_osm_dive_centres_to_operators.sql
--
-- OSM imports put dive centres and scuba shops in `dive_sites` (361
-- `amenity=dive_centre`, 55 `shop=scuba_diving`). They are businesses, not
-- sites: they sat on the chart with a made-up 0-30 m depth and a site page.
--
-- This moves them to `operators` (unclaimed, like the Google Maps rows) and
-- soft-deletes the dive_sites row so the chart and the site list drop them.
-- The operator keeps the OSM id, tags and a link to the old site id; the
-- generated site briefing is deliberately not carried over.

with candidates as (
  select d.id, d.name, d.location, d.country_code, d.metadata
  from public.dive_sites d
  where d.deleted_at is null
    and (
      d.metadata -> 'tags' ->> 'amenity' = 'dive_centre'
      or d.metadata -> 'tags' ->> 'shop' = 'scuba_diving'
    )
    and d.location is not null
    and length(btrim(coalesce(d.name, ''))) > 1
),
to_insert as (
  select
    c.*,
    left(
      coalesce(
        nullif(
          trim(both '-' from regexp_replace(lower(btrim(c.name)), '[^a-z0-9]+', '-', 'g')),
          ''
        ),
        'dive-centre'
      ),
      60
    ) || '-' || left(replace(c.id::text, '-', ''), 8) as slug
  from candidates c
  where not exists (
    select 1
    from public.operators o
    where o.deleted_at is null
      and lower(btrim(o.name)) = lower(btrim(c.name))
      and o.location is not null
      and st_dwithin(o.location, c.location, 500)
  )
)
insert into public.operators
  (name, slug, description, website, address, location, country_code, operator_type, metadata)
select
  btrim(t.name),
  t.slug,
  null,
  coalesce(
    nullif(btrim(t.metadata -> 'tags' ->> 'website'), ''),
    nullif(btrim(t.metadata -> 'tags' ->> 'contact:website'), '')
  ),
  nullif(
    concat_ws(
      ', ',
      nullif(btrim(t.metadata -> 'tags' ->> 'addr:housenumber'), ''),
      nullif(btrim(t.metadata -> 'tags' ->> 'addr:street'), ''),
      nullif(btrim(t.metadata -> 'tags' ->> 'addr:city'), '')
    ),
    ''
  ),
  t.location,
  nullif(t.country_code, 'XX'),
  'dive_center',
  jsonb_build_object(
    'source', 'osm',
    'unclaimed', true,
    'osm_id', t.metadata -> 'osm_id',
    'osm_type', t.metadata -> 'osm_type',
    'tags', t.metadata -> 'tags',
    'moved_from_dive_site', t.id
  )
from to_insert t;

update public.dive_sites d
set deleted_at = now()
where d.deleted_at is null
  and (
    d.metadata -> 'tags' ->> 'amenity' = 'dive_centre'
    or d.metadata -> 'tags' ->> 'shop' = 'scuba_diving'
  );

comment on table public.operators is
  'Dive centers, liveaboards, and resorts. Public profile + private dashboard. OSM centres moved here from dive_sites in migration 152.';