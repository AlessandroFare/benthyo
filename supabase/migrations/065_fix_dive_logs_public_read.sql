-- Migration 065: scope dive-log reads to the operator instead of the world.
--
-- Migration 033 replaced `dive_logs_select_public` with
-- `dive_logs_select_active USING (deleted_at IS NULL OR is_app_admin())`.
-- RLS policies are OR'ed, so that policy matched every non-deleted dive log
-- for every role, including anon: the whole dive-log table became public.
-- Migration 011 explicitly intended dive logs to be owner-only, and
-- `dive_logs_select_own` + `dive_logs_select_public_logbook` already cover
-- the owner and opt-in public-logbook cases.
--
-- The operator dashboard still needs to show dives logged at its sites
-- (`getRecentActivity`), so replace the blanket policy with a membership-
-- scoped one instead of dropping it outright. `operator_id` on dive_logs is
-- optional and often null, so scope by the site list like the dashboard does.

DROP POLICY IF EXISTS dive_logs_select_active ON dive_logs;

DROP POLICY IF EXISTS dive_logs_select_operator ON dive_logs;
CREATE POLICY dive_logs_select_operator ON dive_logs
  FOR SELECT USING (
    deleted_at IS NULL
    AND dive_site_id IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM operator_dive_sites ods
      JOIN operator_users ou ON ou.operator_id = ods.operator_id
      WHERE ods.dive_site_id = dive_logs.dive_site_id
        AND ou.user_id = auth.uid()
    )
  );

-- Public aggregate RPCs read dive_logs as the invoker. With the blanket
-- policy gone they would silently count only public-logbook rows (or none
-- for anon). They expose aggregates only, never rows or PII, so run them
-- with the definer's privileges instead.
ALTER FUNCTION site_dive_conditions(UUID) SECURITY DEFINER;
ALTER FUNCTION site_dive_conditions(UUID) SET search_path = public;
ALTER FUNCTION site_public_card(UUID) SECURITY DEFINER;
ALTER FUNCTION site_public_card(UUID) SET search_path = public;
ALTER FUNCTION recent_divers_at_site(UUID, INTEGER) SECURITY DEFINER;
ALTER FUNCTION recent_divers_at_site(UUID, INTEGER) SET search_path = public;
