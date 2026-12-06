-- 155_allow_inat_sighting_source.sql
--
-- The iNaturalist observations ETL writes sightings.source = 'inat', but the
-- allow-list from migration 050 only had 'inaturalist'. Every row was rejected
-- with sightings_source_check, so the source imported nothing (the weekly
-- report showed inat = 0). Add the name the importer and the matcher use.

ALTER TABLE public.sightings DROP CONSTRAINT IF EXISTS sightings_source_check;
ALTER TABLE public.sightings ADD CONSTRAINT sightings_source_check
  CHECK (source = ANY (ARRAY[
    'user'::text,
    'gbif'::text,
    'obis'::text,
    'seamap'::text,
    'rls'::text,
    'inaturalist'::text,
    'inat'::text,
    'manual'::text
  ]));