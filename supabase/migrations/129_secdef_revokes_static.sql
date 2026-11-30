-- Migration 129: state the SECURITY DEFINER revokes in a static form.
--
-- Migrations 120, 121 and 123 revoked EXECUTE from PUBLIC/anon/authenticated
-- on the functions below inside a DO block with dynamic SQL
-- (`EXECUTE format('REVOKE ALL ON FUNCTION %s ...', r)`). That is correct at
-- runtime, but a static analysis cannot read inside the loop, so every
-- Break-In code audit kept re-flagging these functions as "callable from the
-- API" even though the live ACL has been service_role-only since 121.
--
-- This migration restates the same grant in plain statements a reader and a
-- static scanner can see. It is idempotent: the ACL below is already the live
-- state, so this changes nothing at runtime — it only makes the intent
-- visible. Function signatures are the exact live ones.
--
-- Not here: `operators_insert_auth` (011_rls.sql:117). That policy is the
-- operator self-signup path, and migration 122's BEFORE INSERT trigger forces
-- free/trialing for every non-service caller, so an authenticated insert
-- cannot grant itself a paid plan; it is not a revoke.

REVOKE ALL ON FUNCTION public.apply_medical_session_keys(p_master_key text, p_salt text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.apply_medical_session_keys(p_master_key text, p_salt text) TO service_role;

REVOKE ALL ON FUNCTION public.bulk_set_species_embeddings(p_rows jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.bulk_set_species_embeddings(p_rows jsonb) TO service_role;

REVOKE ALL ON FUNCTION public.confirm_booking(p_booking_id uuid, p_payment_intent_id text, p_client_secret text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.confirm_booking(p_booking_id uuid, p_payment_intent_id text, p_client_secret text) TO service_role;

REVOKE ALL ON FUNCTION public.match_sightings_to_nearby_sites(p_source text, p_radius_km double precision, p_after_id uuid, p_limit integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.match_sightings_to_nearby_sites(p_source text, p_radius_km double precision, p_after_id uuid, p_limit integer) TO service_role;

REVOKE ALL ON FUNCTION public.medical_form_submissions_decrypted(p_submission_id uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.medical_form_submissions_decrypted(p_submission_id uuid) TO service_role;

REVOKE ALL ON FUNCTION public.my_medical_submissions_decrypted(p_user_id uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.my_medical_submissions_decrypted(p_user_id uuid) TO service_role;

REVOKE ALL ON FUNCTION public.notify_mentions(p_body text, p_actor uuid, p_post uuid, p_comment uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.notify_mentions(p_body text, p_actor uuid, p_post uuid, p_comment uuid) TO service_role;

REVOKE ALL ON FUNCTION public.push_notification(p_recipient uuid, p_actor uuid, p_type text, p_post uuid, p_comment uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.push_notification(p_recipient uuid, p_actor uuid, p_type text, p_post uuid, p_comment uuid) TO service_role;

REVOKE ALL ON FUNCTION public.push_notification(p_recipient uuid, p_actor uuid, p_type text, p_post uuid, p_comment uuid, p_subject_kind text, p_subject uuid, p_subject_stat text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.push_notification(p_recipient uuid, p_actor uuid, p_type text, p_post uuid, p_comment uuid, p_subject_kind text, p_subject uuid, p_subject_stat text) TO service_role;

REVOKE ALL ON FUNCTION public.reconcile_unmatched_occurrences(p_source text, p_radius_meters integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.reconcile_unmatched_occurrences(p_source text, p_radius_meters integer) TO service_role;

REVOKE ALL ON FUNCTION public.refresh_site_verification() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.refresh_site_verification() TO service_role;

REVOKE ALL ON FUNCTION public.refresh_species_dive_site_stats() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.refresh_species_dive_site_stats() TO service_role;

REVOKE ALL ON FUNCTION public.run_pgvector_reindex() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.run_pgvector_reindex() TO service_role;

REVOKE ALL ON FUNCTION public.set_operator_subscription(p_operator_id uuid, p_tier text, p_status text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.set_operator_subscription(p_operator_id uuid, p_tier text, p_status text) TO service_role;

REVOKE ALL ON FUNCTION public.set_species_embedding(p_species_id uuid, p_embedding vector) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.set_species_embedding(p_species_id uuid, p_embedding vector) TO service_role;

REVOKE ALL ON FUNCTION public.wants_notification(p_user uuid, p_type text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.wants_notification(p_user uuid, p_type text) TO service_role;
