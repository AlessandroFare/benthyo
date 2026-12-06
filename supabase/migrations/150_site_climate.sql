-- 150_site_climate.sql
--
-- Monthly sea-surface temperature climatology per dive site, so the site page
-- can answer "how warm is the water here in March?" without pretending it is a
-- measurement taken that day.
--
-- Source: NOAA/JPL MUR daily SST climatology v4.1 (2003-2014), served by
-- CoastWatch ERDDAP as `jplMURSST41clim` at 0.01 deg. Public, no key, no
-- account. `etl/site-climate` samples the nearest valid cell for twelve
-- mid-month days and writes one row per month.
--
-- The app labels every row "model", never "measured"; the diver-logged
-- conditions in `SiteConditionsRow` stay the only observed values.

create table if not exists public.site_climate (
  dive_site_id uuid not null references public.dive_sites(id) on delete cascade,
  month        smallint not null check (month between 1 and 12),
  mean_sst_c   numeric(4, 1) not null check (mean_sst_c between -2 and 40),
  source       text not null default 'jpl_mursst_clim_2003_2014',
  updated_at   timestamptz not null default now(),
  primary key (dive_site_id, month)
);

alter table public.site_climate enable row level security;

-- Public catalogue data; writes stay with the service role (no write policy).
drop policy if exists site_climate_select_public on public.site_climate;
create policy site_climate_select_public on public.site_climate
  for select using (true);

grant select on public.site_climate to anon, authenticated;
grant all on public.site_climate to service_role;

comment on table public.site_climate is
  'Monthly mean sea-surface temperature per dive site from a public climatology. A model value, not a measurement.';
comment on column public.site_climate.source is
  'Dataset that produced the value; currently jpl_mursst_clim_2003_2014.';
