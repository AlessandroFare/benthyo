-- 128_restrict_recent_divers_to_authenticated.sql
--
-- `recent_divers_at_site` returns named users (username, full name, avatar,
-- certification, last dive date and dive count at a site). It is a buddy-finder
-- read for signed-in divers, but the platform's default grants left it callable
-- with the publishable key: an anonymous visitor could enumerate who dived where.
--
-- Restricted to authenticated; no client calls it today, so nothing breaks.

REVOKE EXECUTE ON FUNCTION public.recent_divers_at_site(uuid, integer)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.recent_divers_at_site(uuid, integer)
  TO authenticated, service_role;
