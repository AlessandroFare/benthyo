-- Migration 096: one composite index for the dive-sites list.
--
-- NOT APPLIED YET (written 2026-11-26). The production database is unreachable
-- from the dev machine: the pooler accepts the TCP connection and then never
-- answers the SSLRequest (12 s silence on both 5432 and 6543), and the direct
-- host is IPv6-only. Run this from the Supabase SQL editor, or `supabase db
-- push` when the CLI works again. Until then the dashboard's Sites page keeps
-- paying the cost described below.
--
-- Why. `GET /api/v1/dive-sites` always constrains `site_status` and always
-- orders by `name` (apps/api/src/dive-sites/dive-sites.service.ts:65-76), and
-- neither column is indexed. So every page sorts all 50,012 rows, and the
-- `count: 'exact'` beside it walks the whole table. Measured 2026-11-26:
--
--   sites?limit=20&page=1          287 ms warm, 3.7 s cold -> statement timeout
--   sites?site_status=wreck_registry  716 ms
--   sites?country_code=IT           99 ms   (idx_dive_sites_country exists)
--
-- The cold case is a hard failure, not slowness: the dashboard gets
-- `error=canceling statement due to statement timeout` on the first load after
-- the database has been idle.
--
-- The composite index serves the filter, the sort and the count at once, so it
-- replaces the two separate indexes a naive fix would add. Expected ~1.3 MB.
--
-- CONCURRENTLY keeps writes open while it builds and cannot run inside a
-- transaction block: apply it on its own, not wrapped in BEGIN/COMMIT.

CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_dive_sites_status_name
  ON public.dive_sites (site_status, name);

-- Afterwards, verify the planner uses it:
--   explain analyze select * from dive_sites
--    where site_status = 'dive_site' order by name limit 20;