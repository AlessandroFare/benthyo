-- Bulk ETL imports were quadratic: every inserted sighting ran
-- maintain_sighting_aggregates(), which (a) rescanned sightings to recompute a
-- (species, site) aggregate and (b) upserted a user_life_list row. ETL rows are
-- written under the benthyo_etl system user, so ON CONFLICT (user_id,
-- species_id) fired for that account once per row. Measured: 5k rows took 90s
-- at 20k rows in, and 8 min by 30k in.
--
-- Fix: the trigger now handles only real user activity (source = 'user'). ETL
-- rows get their (species, site) aggregates in one set-based pass at the end of
-- the source run, via refresh_species_dive_site_stats().

CREATE OR REPLACE FUNCTION maintain_sighting_aggregates()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
  v_species_id  UUID;
  v_site_id     UUID;
  v_user_id     UUID;
  v_avg_depth   NUMERIC(5, 1);
  v_count       INTEGER;
  v_last_seen   TIMESTAMPTZ;
  v_best_months INTEGER[];
  v_first_seen  TIMESTAMPTZ;
  v_total       INTEGER;
  v_sites       UUID[];
BEGIN
  IF TG_OP = 'DELETE' THEN
    v_species_id := OLD.species_id;
    v_site_id    := OLD.dive_site_id;
    v_user_id    := OLD.user_id;
  ELSE
    v_species_id := NEW.species_id;
    v_site_id    := NEW.dive_site_id;
    v_user_id    := NEW.user_id;
  END IF;

  -- ETL-sourced rows are bulk data: recomputing an aggregate per row made the
  -- import quadratic. Their site stats are rebuilt by
  -- refresh_species_dive_site_stats() after each source run.
  IF COALESCE(NEW.source, OLD.source, 'user') <> 'user' THEN
    RETURN COALESCE(NEW, OLD);
  END IF;

  -- ── species_dive_site_stats (skip if no site) ────────────────────
  IF v_site_id IS NOT NULL THEN
    SELECT
      count(*), avg(depth_m), max(observed_at),
      array_agg(DISTINCT extract(month from observed_at)::int)
    INTO v_count, v_avg_depth, v_last_seen, v_best_months
    FROM sightings
    WHERE species_id = v_species_id AND dive_site_id = v_site_id;

    IF v_count = 0 THEN
      DELETE FROM species_dive_site_stats
      WHERE species_id = v_species_id AND dive_site_id = v_site_id;
    ELSE
      INSERT INTO species_dive_site_stats
        (species_id, dive_site_id, sighting_count, last_seen_at, avg_depth_m, best_season)
      VALUES
        (v_species_id, v_site_id, v_count, v_last_seen, v_avg_depth, coalesce(v_best_months, '{}'))
      ON CONFLICT (species_id, dive_site_id) DO UPDATE SET
        sighting_count = EXCLUDED.sighting_count,
        last_seen_at   = EXCLUDED.last_seen_at,
        avg_depth_m    = EXCLUDED.avg_depth_m,
        best_season    = EXCLUDED.best_season;
    END IF;
  END IF;

  -- ── user_life_list (always recompute; doesn't depend on site) ────
  IF TG_OP = 'DELETE' THEN
    SELECT count(*) INTO v_total FROM sightings
    WHERE user_id = v_user_id AND species_id = v_species_id;
    IF v_total = 0 THEN
      DELETE FROM user_life_list
      WHERE user_id = v_user_id AND species_id = v_species_id;
    ELSE
      SELECT min(observed_at), array_agg(DISTINCT dive_site_id)
        INTO v_first_seen, v_sites
      FROM sightings
      WHERE user_id = v_user_id AND species_id = v_species_id;
      UPDATE user_life_list SET
        first_seen_at = v_first_seen,
        total_sightings = v_total,
        site_ids = coalesce(v_sites, '{}')
      WHERE user_id = v_user_id AND species_id = v_species_id;
    END IF;
  ELSE
    SELECT min(observed_at), count(*), array_agg(DISTINCT dive_site_id)
      INTO v_first_seen, v_total, v_sites
    FROM sightings
    WHERE user_id = v_user_id AND species_id = v_species_id;
    INSERT INTO user_life_list
      (user_id, species_id, first_seen_at, total_sightings, site_ids)
    VALUES
      (v_user_id, v_species_id, v_first_seen, v_total, coalesce(v_sites, '{}'))
    ON CONFLICT (user_id, species_id) DO UPDATE SET
      first_seen_at = EXCLUDED.first_seen_at,
      total_sightings = EXCLUDED.total_sightings,
      site_ids = EXCLUDED.site_ids;
  END IF;

  RETURN COALESCE(NEW, OLD);
END;
$$;

-- One set-based pass instead of one aggregate per row. Called by the source
-- ETL after linking sightings, and by an operator after any manual change.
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
  GROUP BY s.species_id, s.dive_site_id
  ON CONFLICT (species_id, dive_site_id) DO UPDATE SET
    sighting_count = EXCLUDED.sighting_count,
    last_seen_at   = EXCLUDED.last_seen_at,
    avg_depth_m    = EXCLUDED.avg_depth_m,
    best_season    = EXCLUDED.best_season;

  GET DIAGNOSTICS v_rows = ROW_COUNT;

  -- A (species, site) pair whose last sighting was relinked or removed.
  DELETE FROM species_dive_site_stats sdss
  WHERE NOT EXISTS (
    SELECT 1 FROM sightings s
    WHERE s.species_id = sdss.species_id AND s.dive_site_id = sdss.dive_site_id
  );

  RETURN v_rows;
END;
$$;

GRANT EXECUTE ON FUNCTION refresh_species_dive_site_stats() TO service_role;

-- Life-list rows the old trigger accumulated for the ETL system account; the
-- account is not a diver and its list is an import artefact.
DELETE FROM user_life_list
WHERE user_id IN (SELECT id FROM users WHERE username::text = 'benthyo_etl');
