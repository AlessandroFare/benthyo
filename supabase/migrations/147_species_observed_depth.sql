-- 147_species_observed_depth.sql
--
-- `species.min_depth_m` / `max_depth_m` are the species' biological range, and
-- 2,233 species still have neither. FishBase would fill them (CC BY-NC, so it
-- stays off), but the app already holds 10,622 sightings with a depth across
-- 2,367 species — the range divers actually met each animal at.
--
-- That is a different fact from the biological range: divers choose where they
-- swim, so the observed depth is a dive-log statistic, not a field-guide one.
-- Writing it into the official columns would silently relabel a biased sample
-- as the species' range. Instead it is derived here, always fresh, and a card
-- can show it as "Observed 12–28 m (n=41)" next to the official range.
--
-- A view, not a stored column: sightings change continuously, the aggregate is
-- one pass over 10k rows, and nothing has to refresh it. Sightings are public
-- read (migration 011), so security_invoker keeps the view honest for anon.

create or replace view public.species_observed_depth
with (security_invoker = true) as
select
  s.species_id,
  count(*)::int                                                   as sightings_with_depth,
  percentile_disc(0.1) within group (order by s.depth_m)          as depth_p10_m,
  percentile_disc(0.5) within group (order by s.depth_m)          as depth_median_m,
  percentile_disc(0.9) within group (order by s.depth_m)          as depth_p90_m,
  min(s.depth_m)                                                  as depth_min_m,
  max(s.depth_m)                                                  as depth_max_m,
  max(s.observed_at)                                              as last_seen_at
from public.sightings s
where s.depth_m is not null
  and s.species_id is not null
group by s.species_id;

comment on view public.species_observed_depth is
  'Depth range divers actually logged per species (sightings.depth_m). A '
  'dive-log statistic, deliberately not written to species.min/max_depth_m: '
  'use it as a fallback label ("observed"), never as the biological range.';

grant select on public.species_observed_depth to anon, authenticated;