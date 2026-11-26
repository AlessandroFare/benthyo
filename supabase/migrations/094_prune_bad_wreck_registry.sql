-- Migration 094: remove the wreck rows the EMODnet mapper should never have
-- written, now that it no longer does.
--
-- Two defects in `etl/emodnet-wrecks/index.ts`, both fixed in code:
--
--   1. `depth` on the `wwshipwrecks` layer is a STRING, so the WFS CQL filter
--      `depth < 50` compares lexically. It matches "175", "330", "1200" (they
--      sort before "50") and even "n/a", while reporting a plausible-looking
--      count of 18,820. 286 rows landed with a known least depth past 50 m.
--   2. `prop()` returns the literal "n/a" as a non-empty string, so the name
--      check `if (!name) return null` accepted it. 3,113 rows are named "n/a" —
--      63% of the 4,936 rows from that source.
--
-- Registry stubs are recoverable, so soft-delete (with a reason) rather than
-- DELETE, exactly as migration 086 did for the Wikidata junk. Nothing here is a
-- dive target: a wreck whose shallowest point is 50 m down is not diveable, and
-- "n/a" is not a name a diver can search for.
--
-- Run once, alone, in a quiet window (see scripts/prod-sql.mjs --no-timeout).

BEGIN;

DO $$
DECLARE
  n_placeholder BIGINT;
  n_deep        BIGINT;
BEGIN
  SELECT count(*) INTO n_placeholder
  FROM public.dive_sites ds
  WHERE ds.deleted_at IS NULL
    AND ds.site_status = 'wreck_registry'
    AND lower(trim(ds.name)) IN ('n/a', 'na', 'n.a.', 'unknown', 'unnamed', '-', '?', 'none', 'null', 'no name');

  SELECT count(*) INTO n_deep
  FROM public.dive_sites ds
  WHERE ds.deleted_at IS NULL
    AND ds.site_status = 'wreck_registry'
    AND ds.depth_min > 50;

  RAISE NOTICE 'pruning % placeholder-named and % over-depth registry wrecks', n_placeholder, n_deep;
END $$;

UPDATE public.dive_sites ds
SET deleted_at = now(),
    delete_reason = 'source left the wreck unnamed ("n/a")'
WHERE ds.deleted_at IS NULL
  AND ds.site_status = 'wreck_registry'
  AND lower(trim(ds.name)) IN ('n/a', 'na', 'n.a.', 'unknown', 'unnamed', '-', '?', 'none', 'null', 'no name')
  AND NOT EXISTS (SELECT 1 FROM public.sightings s WHERE s.dive_site_id = ds.id);

UPDATE public.dive_sites ds
SET deleted_at = now(),
    delete_reason = 'least depth beyond diveable range (source depth filter is a string comparison)'
WHERE ds.deleted_at IS NULL
  AND ds.site_status = 'wreck_registry'
  AND ds.depth_min > 50
  AND NOT EXISTS (SELECT 1 FROM public.sightings s WHERE s.dive_site_id = ds.id);

COMMIT;
