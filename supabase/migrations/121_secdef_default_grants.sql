-- Migration 121: close the rest of what the Break-In pass got through.
--
-- Migration 120 locked the medical key derivation and the maintenance RPCs.
-- Probing the live project afterwards (publishable key only) showed a second
-- class of the same mistake: Supabase's ALTER DEFAULT PRIVILEGES hands
-- EXECUTE on every new public function to anon and authenticated, so a
-- `REVOKE ... FROM PUBLIC` alone does not remove those two explicit grants.
-- These functions are SECURITY DEFINER and were reachable without a login:
--
--   push_notification / notify_mentions  an anonymous caller could insert a
--       notification for any recipient, attributed to any actor (verified: a
--       forged row landed and was deleted again).
--   wants_notification                   read any user's notification prefs.
--   apply_medical_session_keys           set the medical key GUCs for a call.
--   set_operator_subscription            intended service-role only.
--   confirm_booking                      intended service-role only (the body
--                                        also checks the role, belt and braces).
--   _sync_sighting_photo_urls            maintenance.
--
-- Everything else reachable by anon is either a predicate RLS needs
-- (is_app_admin, is_trip_*, shares_operator_with, can_edit_site_briefing), a
-- public read by design (site_public_card, site_dive_conditions,
-- recent_divers_at_site, dive_site_save_count, monthly_species_leaderboard),
-- or checks auth.uid() internally (book_slot, cancel_booking, join_waitlist,
-- leave_waitlist, export_user_data, operator_*, prune_soft_deleted,
-- list/restore_soft_deleted, soft_delete_row, citizen_science_impact).

DO $$
DECLARE
  r REGPROCEDURE;
  locked TEXT[] := ARRAY[
    'push_notification',
    'notify_mentions',
    'wants_notification',
    'apply_medical_session_keys',
    'set_operator_subscription',
    'confirm_booking',
    '_sync_sighting_photo_urls'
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
