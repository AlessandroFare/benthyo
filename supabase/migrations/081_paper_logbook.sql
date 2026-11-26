-- 081_paper_logbook.sql
-- Carrying on from a paper logbook.
--
-- A diver with 400 dives in a paper book should not have to retype a number on
-- every dive, and their lifetime totals should include the dives that happened
-- before Benthyo. Two counters on the diver's row record the paper logbook:
-- how many dives were in it, and how much bottom time they held. The app adds
-- them to the logged dives for the running total and seeds the next dive
-- number from them.

alter table public.users
  add column if not exists prior_dive_count integer not null default 0
    check (prior_dive_count >= 0),
  add column if not exists prior_bottom_time_minutes integer not null default 0
    check (prior_bottom_time_minutes >= 0);

comment on column public.users.prior_dive_count is
  'Dives logged on paper before Benthyo; the running total and the next dive number start from here.';
comment on column public.users.prior_bottom_time_minutes is
  'Bottom time logged on paper before Benthyo, in minutes.';
