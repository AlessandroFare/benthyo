-- Migration 120: close what the Break-In pass got through.
--
-- Findings (see SECURITY_AUDIT.md and .break-in/findings.json):
--
--   1. The medical key-derivation helpers were executable by `anon`. Anyone
--      holding the public (publishable) key could ask `medical_operator_key()`
--      for the AES key a submission is encrypted with, and
--      `medical_master_key_v2()` / `medical_key_salt()` for the master secret
--      whenever the runtime GUC happens to be set. Key derivation is now
--      service_role only.
--
--   2. A set of maintenance RPCs (reindex, aggregate refresh, merge) could be
--      run unauthenticated. Nobody but the service role calls them; they are
--      now revoked from anon/authenticated.
--
--   3. `is_app_admin()` granted admin to any account named admin,
--      benthyo_admin or root. A user can rename themselves, and rename is
--      allowed by `users_update_own`, so the name was a self-service admin
--      password. Only `app_metadata.is_admin` and the service roles grant it
--      now.
--
--   4. `users_update_own` let a user write `taxonomy_expert` (a moderator
--      role), `total_dives` and the soft-delete columns on their own row. A
--      BEFORE UPDATE trigger now refuses those writes for everyone but an app
--      admin / the service role.
--
--   5. `dive_sites_insert_auth` checked only `auth.role()`, so a member could
--      insert a site with someone else's `created_by`. The check now pins it
--      to the caller.
--
--   6. `critter_group_site_counts` is a view without `security_invoker`, so it
--      read its base tables as the owner. Every source table is public-read, so
--      nothing leaked; the flag is set so a future private column stays private.

-- ---------------------------------------------------------------------------
-- 1 + 2. Revoke EXECUTE from the API roles on functions only the service role
--        (or a SECURITY DEFINER caller) should run.
-- ---------------------------------------------------------------------------
DO $$
DECLARE
  r REGPROCEDURE;
  locked TEXT[] := ARRAY[
    -- key derivation + the crypto primitives themselves
    'medical_master_key_v2',
    'medical_key_salt',
    'medical_operator_key',
    'medical_operator_key_v1',
    'medical_operator_key_v2',
    'medical_user_key_v1',
    'medical_user_key_v2',
    'encrypt_medical_answers',
    'encrypt_medical_answers_user',
    'decrypt_medical_answers',
    'decrypt_medical_answers_user',
    -- maintenance: heavy or destructive, run by ETL / the service role only
    'hnsw_reindex_sql',
    'run_pgvector_reindex',
    'refresh_site_verification',
    'refresh_species_dive_site_stats',
    'dive_site_merge_candidates',
    'prune_inat_identify_cache',
    'reconcile_unmatched_occurrences',
    'match_sightings_to_nearby_sites',
    'bulk_set_species_embeddings',
    'set_species_embedding'
  ];
BEGIN
  FOR r IN
    SELECT p.oid::regprocedure
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = ANY (locked)
  LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated', r);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO service_role', r);
  END LOOP;
END;
$$;

-- ---------------------------------------------------------------------------
-- 3. Admin is a JWT app_metadata claim, never a username.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION is_app_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    coalesce(
      (auth.jwt() -> 'app_metadata' ->> 'is_admin') = 'true',
      false
    )
    OR current_setting('role', true)
       IN ('service_role', 'supabase_admin', 'postgres');
$$;

COMMENT ON FUNCTION is_app_admin() IS
  'True for the service role, postgres, or a user whose app_metadata.is_admin is true. Never a username.';

-- ---------------------------------------------------------------------------
-- 4. A user may edit their own profile, not their own rank.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION protect_privileged_user_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF is_app_admin() THEN
    RETURN NEW;
  END IF;

  IF NEW.taxonomy_expert IS DISTINCT FROM OLD.taxonomy_expert THEN
    RAISE EXCEPTION 'taxonomy_expert is set by the platform, not editable'
      USING ERRCODE = '42501';
  END IF;
  IF NEW.total_dives IS DISTINCT FROM OLD.total_dives THEN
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
$$;

DROP TRIGGER IF EXISTS trg_protect_privileged_user_columns ON users;
CREATE TRIGGER trg_protect_privileged_user_columns
  BEFORE UPDATE ON users
  FOR EACH ROW
  EXECUTE FUNCTION protect_privileged_user_columns();

-- ---------------------------------------------------------------------------
-- 5. A new site belongs to whoever inserted it.
-- ---------------------------------------------------------------------------
DROP POLICY IF EXISTS dive_sites_insert_auth ON dive_sites;
CREATE POLICY dive_sites_insert_auth ON dive_sites
  FOR INSERT
  WITH CHECK (
    auth.role() = 'authenticated'
    AND created_by = auth.uid()
  );

-- ---------------------------------------------------------------------------
-- 6. The aggregate view reads as its caller.
-- ---------------------------------------------------------------------------
ALTER VIEW public.critter_group_site_counts SET (security_invoker = true);