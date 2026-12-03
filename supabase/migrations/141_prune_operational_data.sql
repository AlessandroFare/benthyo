-- 141_prune_operational_data.sql
--
-- The DB is on the 500 MB free tier. Two append-only tables grew without any
-- retention: `supabase_functions.hooks` stored 254,820 webhook rows in two
-- weeks (one per sighting insert, ETL included) and `dead_letter` keeps whole
-- payloads. `prune_soft_deleted()` already exists but was never scheduled.
--
-- This function is the scheduled clean-up, called daily by
-- .github/workflows/retention.yml with the service-role key. It deletes old
-- operational logs only: no user content (dive logs, sightings, messages,
-- photos) is touched.

CREATE OR REPLACE FUNCTION public.prune_operational_data(
  p_notification_days integer DEFAULT 90,
  p_dead_letter_days  integer DEFAULT 90,
  p_hook_days         integer DEFAULT 7
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  n_notif integer;
  n_dead  integer;
  n_hooks integer;
BEGIN
  DELETE FROM public.notifications
  WHERE created_at < now() - make_interval(days => greatest(p_notification_days, 1));
  GET DIAGNOSTICS n_notif = ROW_COUNT;

  DELETE FROM public.dead_letter
  WHERE created_at < now() - make_interval(days => greatest(p_dead_letter_days, 1));
  GET DIAGNOSTICS n_dead = ROW_COUNT;

  -- Supabase's webhook log. The webhook should itself be filtered to
  -- source = 'user' (done in the dashboard); until then this caps the growth.
  BEGIN
    DELETE FROM supabase_functions.hooks
    WHERE created_at < now() - make_interval(days => greatest(p_hook_days, 1));
    GET DIAGNOSTICS n_hooks = ROW_COUNT;
  EXCEPTION WHEN insufficient_privilege OR undefined_table THEN
    n_hooks := 0;
  END;

  -- pg_net keeps the last HTTP response body; one big response was 56 MB.
  BEGIN
    TRUNCATE TABLE net._http_response;
  EXCEPTION WHEN insufficient_privilege OR undefined_table THEN
    NULL;
  END;

  -- Rows soft-deleted by users or merges, after 30 days.
  PERFORM public.prune_soft_deleted(30, false);

  RETURN jsonb_build_object(
    'notifications', n_notif,
    'dead_letter', n_dead,
    'hooks', n_hooks
  );
END;
$$;

REVOKE EXECUTE ON FUNCTION public.prune_operational_data(integer, integer, integer)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.prune_operational_data(integer, integer, integer)
  TO service_role;