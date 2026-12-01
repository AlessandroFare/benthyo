-- Migration 130: unblock the CRUD paths that AFTER-trigger maintenance and
-- upsert conflict handling were rejecting.
--
-- Symptom: a brand-new account could not save a dive log at all, and saving a
-- sighting failed the same way. Neither row ever reached the database, so the
-- app's "offline queue" fallback swallowed the error and the diver saw nothing.
--
-- Cause 1 — users.total_dives. `dive_logs_count_update` is an AFTER INSERT OR
-- DELETE trigger that increments/decrements `public.users.total_dives`. The
-- BEFORE UPDATE guard `protect_privileged_user_columns` rejected any change to
-- total_dives from a non-admin (42501), and that abort propagated to the
-- dive_logs insert/delete itself. A nested trigger invocation can only be the
-- platform's own maintenance, so the guard now lets it through and keeps
-- rejecting a direct client update (pg_trigger_depth() is 1 there).
--
-- Cause 2 — platform aggregate tables. `award_depth_badges` (dive_logs AFTER
-- INSERT) writes `user_badges`, and `maintain_sighting_aggregates` (sightings
-- AFTER INSERT/UPDATE/DELETE) writes `user_life_list` and
-- `species_dive_site_stats`. All three tables have RLS with SELECT-only
-- policies, and neither function was SECURITY DEFINER, so the write ran as the
-- diver and violated RLS, aborting the parent insert. Both are platform
-- maintenance and now run as their owner (postgres), with a pinned search path.
--
-- Cause 3 — upsert conflict path. `PostgREST upsert` (merge-duplicates) needs
-- an UPDATE policy to resolve a conflict. saved_sites, operator_follows,
-- user_follows and feed_post_likes only had INSERT/DELETE, so saving an
-- already-saved row failed. trip_sites had INSERT but no DELETE, so removing a
-- site from a trip failed. `trip_members` is intentionally left without an
-- UPDATE policy: its client call passes `ignoreDuplicates: true`.

-- ─── 1. users.total_dives guard: allow platform maintenance ────────────────
CREATE OR REPLACE FUNCTION public.protect_privileged_user_columns()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
BEGIN
  IF is_app_admin() THEN
    RETURN NEW;
  END IF;

  IF NEW.taxonomy_expert IS DISTINCT FROM OLD.taxonomy_expert THEN
    RAISE EXCEPTION 'taxonomy_expert is set by the platform, not editable'
      USING ERRCODE = '42501';
  END IF;
  -- pg_trigger_depth() > 1 means this UPDATE came from another trigger (the
  -- dive-log counter), i.e. the platform is maintaining the column.
  IF NEW.total_dives IS DISTINCT FROM OLD.total_dives
     AND pg_trigger_depth() <= 1 THEN
    RAISE EXCEPTION 'total_dives is maintained by the platform'
      USING ERRCODE = '42501';
  END IF;
  IF NEW.deleted_at IS DISTINCT FROM OLD.deleted_at
     OR NEW.deleted_by IS DISTINCT FROM OLD.deleted_by
     OR NEW.delete_reason IS DISTINCT FROM OLD.delete_reason THEN
    RAISE EXCEPTION 'soft-delete columns are not editable'
      USING ERRCODE = '42501';
  END IF;

  RETURN NEW;
END;
$function$;

-- ─── 2. badge award on dive-log insert ─────────────────────────────────────
CREATE OR REPLACE FUNCTION public.award_depth_badges()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  badge_row RECORD;
BEGIN
  FOR badge_row IN
    SELECT id, criteria_value FROM badges WHERE criteria_type = 'max_depth'
  LOOP
    IF NEW.max_depth_m >= (badge_row.criteria_value->>'depth_m')::numeric THEN
      INSERT INTO user_badges (user_id, badge_id, context_json)
      VALUES (NEW.user_id, badge_row.id, jsonb_build_object('dive_log_id', NEW.id, 'max_depth_m', NEW.max_depth_m))
      ON CONFLICT (user_id, badge_id) DO NOTHING;
    END IF;
  END LOOP;
  RETURN NEW;
END;
$function$;

-- ─── 3. sighting aggregates on sighting insert/update/delete ───────────────
CREATE OR REPLACE FUNCTION public.maintain_sighting_aggregates()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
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
$function$;

-- ─── 4. upsert conflict path and trip-site removal ─────────────────────────
CREATE POLICY saved_sites_update_own ON public.saved_sites
  FOR UPDATE TO public
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY operator_follows_update_own ON public.operator_follows
  FOR UPDATE TO public
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY user_follows_update_own ON public.user_follows
  FOR UPDATE TO public
  USING (auth.uid() = follower_id)
  WITH CHECK (auth.uid() = follower_id);

CREATE POLICY feed_post_likes_update_own ON public.feed_post_likes
  FOR UPDATE TO public
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY trip_sites_delete ON public.trip_sites
  FOR DELETE TO public
  USING (is_trip_leader(trip_id, auth.uid()));