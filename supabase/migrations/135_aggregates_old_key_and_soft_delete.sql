-- 135_aggregates_old_key_and_soft_delete.sql
--
-- Two defects in the sighting aggregates (species_dive_site_stats,
-- user_life_list):
--
--   1. On UPDATE the trigger recomputed only the NEW (species, site, user). When
--      an expert correction changes species_id (corrections.service.ts) or a log
--      is relinked to another site, the OLD species kept a stale life-list row
--      and the OLD (species, site) kept inflated stats.
--   2. Neither the trigger nor refresh_species_dive_site_stats() filtered
--      `deleted_at`, so soft-deleted sightings kept counting in the heatmap and
--      the life list.
--
-- Fix: recompute both keys (deduplicated) on every change, and ignore
-- soft-deleted rows everywhere.

CREATE OR REPLACE FUNCTION public.maintain_sighting_aggregates()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_new_species UUID;
  v_new_site    UUID;
  v_new_user    UUID;
  v_old_species UUID;
  v_old_site    UUID;
  v_old_user    UUID;
  v_avg_depth   NUMERIC(5, 1);
  v_count       INTEGER;
  v_last_seen   TIMESTAMPTZ;
  v_best_months INTEGER[];
  v_first_seen  TIMESTAMPTZ;
  v_total       INTEGER;
  v_sites       UUID[];
  r             record;
BEGIN
  -- ETL-sourced rows are bulk data: recomputing an aggregate per row made the
  -- import quadratic. Their site stats are rebuilt by
  -- refresh_species_dive_site_stats() after each source run.
  IF COALESCE(NEW.source, OLD.source, 'user') <> 'user' THEN
    RETURN COALESCE(NEW, OLD);
  END IF;

  IF TG_OP = 'DELETE' THEN
    v_old_species := OLD.species_id;
    v_old_site    := OLD.dive_site_id;
    v_old_user    := OLD.user_id;
  ELSE
    v_new_species := NEW.species_id;
    v_new_site    := NEW.dive_site_id;
    v_new_user    := NEW.user_id;
    IF TG_OP = 'UPDATE' THEN
      v_old_species := OLD.species_id;
      v_old_site    := OLD.dive_site_id;
      v_old_user    := OLD.user_id;
    END IF;
  END IF;

  -- Recompute the NEW key, and the OLD one too when it differs (UNION removes
  -- the duplicate on a plain INSERT/DELETE or an UPDATE that keeps the key).
  FOR r IN
    SELECT v_new_species AS species_id, v_new_site AS dive_site_id, v_new_user AS user_id
    UNION
    SELECT v_old_species, v_old_site, v_old_user
  LOOP
    IF r.species_id IS NULL AND r.user_id IS NULL THEN
      CONTINUE;
    END IF;

    -- ── species_dive_site_stats ──────────────────────────────────────
    IF r.species_id IS NOT NULL AND r.dive_site_id IS NOT NULL THEN
      SELECT count(*), avg(depth_m), max(observed_at),
             array_agg(DISTINCT extract(month from observed_at)::int)
      INTO v_count, v_avg_depth, v_last_seen, v_best_months
      FROM sightings
      WHERE species_id = r.species_id AND dive_site_id = r.dive_site_id
        AND deleted_at IS NULL;

      IF v_count = 0 THEN
        DELETE FROM species_dive_site_stats
        WHERE species_id = r.species_id AND dive_site_id = r.dive_site_id;
      ELSE
        INSERT INTO species_dive_site_stats
          (species_id, dive_site_id, sighting_count, last_seen_at, avg_depth_m, best_season)
        VALUES
          (r.species_id, r.dive_site_id, v_count, v_last_seen, v_avg_depth, coalesce(v_best_months, '{}'))
        ON CONFLICT (species_id, dive_site_id) DO UPDATE SET
          sighting_count = EXCLUDED.sighting_count,
          last_seen_at   = EXCLUDED.last_seen_at,
          avg_depth_m    = EXCLUDED.avg_depth_m,
          best_season    = EXCLUDED.best_season;
      END IF;
    END IF;

    -- ── user_life_list ───────────────────────────────────────────────
    IF r.species_id IS NOT NULL AND r.user_id IS NOT NULL THEN
      SELECT count(*), min(observed_at), array_agg(DISTINCT dive_site_id)
      INTO v_total, v_first_seen, v_sites
      FROM sightings
      WHERE user_id = r.user_id AND species_id = r.species_id AND deleted_at IS NULL;

      IF v_total = 0 THEN
        DELETE FROM user_life_list
        WHERE user_id = r.user_id AND species_id = r.species_id;
      ELSE
        INSERT INTO user_life_list
          (user_id, species_id, first_seen_at, total_sightings, site_ids)
        VALUES
          (r.user_id, r.species_id, v_first_seen, v_total, coalesce(v_sites, '{}'))
        ON CONFLICT (user_id, species_id) DO UPDATE SET
          first_seen_at = EXCLUDED.first_seen_at,
          total_sightings = EXCLUDED.total_sightings,
          site_ids = EXCLUDED.site_ids;
      END IF;
    END IF;
  END LOOP;

  RETURN COALESCE(NEW, OLD);
END;
$function$;

CREATE OR REPLACE FUNCTION refresh_species_dive_site_stats()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_rows INTEGER;
BEGIN
  INSERT INTO species_dive_site_stats
    (species_id, dive_site_id, sighting_count, last_seen_at, avg_depth_m, best_season)
  SELECT
    s.species_id,
    s.dive_site_id,
    count(*),
    max(s.observed_at),
    avg(s.depth_m),
    array_agg(DISTINCT extract(month from s.observed_at)::int)
  FROM sightings s
  WHERE s.dive_site_id IS NOT NULL
    AND s.deleted_at IS NULL
  GROUP BY s.species_id, s.dive_site_id
  ON CONFLICT (species_id, dive_site_id) DO UPDATE SET
    sighting_count = EXCLUDED.sighting_count,
    last_seen_at   = EXCLUDED.last_seen_at,
    avg_depth_m    = EXCLUDED.avg_depth_m,
    best_season    = EXCLUDED.best_season;

  GET DIAGNOSTICS v_rows = ROW_COUNT;

  -- A (species, site) pair whose last live sighting was relinked or removed.
  DELETE FROM species_dive_site_stats sdss
  WHERE NOT EXISTS (
    SELECT 1 FROM sightings s
    WHERE s.species_id = sdss.species_id AND s.dive_site_id = sdss.dive_site_id
      AND s.deleted_at IS NULL
  );

  RETURN v_rows;
END;
$$;

GRANT EXECUTE ON FUNCTION refresh_species_dive_site_stats() TO service_role;
