-- Migration 097: the rest of the fields a diver knows from the PADI logbook.
--
-- Migration 007 held what was under water, 077 held the weather, the exposure
-- suit and the lead. Comparing our form with the PADI "Create log" form, these
-- are the fields a diver coming from that app looks for and does not find here:
--
--   Type of dive  shore / boat  -> water_entry (AccessType is a site property,
--                   the log needs its own answer for the dive as done)
--   Water type    salt / fresh  -> water_type
--   Body of water ocean, lake, quarry, river -> body_of_water
--   Surge         light/medium/strong -> surge_strength (current is the water
--                   moving the diver along; surge is the back-and-forth)
--   Weight feel   light / good / heavy -> weight_feel (was the lead right?)
--   Cylinder      steel / aluminum / other -> cylinder_material
--   Gas mixture   EANx40, "enriched", rebreather were missing from gas_mix
--   O2 / N2 / He  percentages -> o2_pct, n2_pct, he_pct
--   Additional gear hood, gloves, boots, ... -> gear_type gains the values, the
--                   log already carries gear_item_ids
--
-- Two PADI fields are deliberately not copied: its "Visibility" and "Waves"
-- chips (High/Average/Low, None/Small/Medium/Large) restate visibility_m and
-- swell_m as buckets, and we already store the number, which is no less
-- accurate and can be bucketed on read. Weight feel is kept because it is a
-- subjective judgement (was that 6 kg right for me?), not a restatement.

-- ---------------------------------------------------------------- enums
do $$
begin
  if not exists (select 1 from pg_type where typname = 'water_entry') then
    create type public.water_entry as enum ('shore', 'boat', 'liveaboard', 'other');
  end if;
  if not exists (select 1 from pg_type where typname = 'water_type') then
    create type public.water_type as enum ('salt', 'fresh');
  end if;
  if not exists (select 1 from pg_type where typname = 'body_of_water') then
    create type public.body_of_water as enum
      ('ocean', 'sea', 'lake', 'quarry', 'river', 'spring', 'other');
  end if;
  if not exists (select 1 from pg_type where typname = 'surge_strength') then
    create type public.surge_strength as enum ('light', 'moderate', 'strong');
  end if;
  if not exists (select 1 from pg_type where typname = 'weight_feel') then
    create type public.weight_feel as enum ('light', 'good', 'heavy');
  end if;
  if not exists (select 1 from pg_type where typname = 'cylinder_material') then
    create type public.cylinder_material as enum ('steel', 'aluminum', 'other');
  end if;
end $$;

-- New values on existing enums. IF NOT EXISTS keeps the migration re-runnable.
alter type public.gas_mix add value if not exists 'nitrox40';
alter type public.gas_mix add value if not exists 'enriched';
alter type public.gas_mix add value if not exists 'rebreather';

alter type public.gear_type add value if not exists 'hood';
alter type public.gear_type add value if not exists 'gloves';
alter type public.gear_type add value if not exists 'boots';
alter type public.gear_type add value if not exists 'weights';
alter type public.gear_type add value if not exists 'smb';
alter type public.gear_type add value if not exists 'compass';
alter type public.gear_type add value if not exists 'knife';
alter type public.gear_type add value if not exists 'light';
alter type public.gear_type add value if not exists 'diveskin';

-- ---------------------------------------------------------------- columns
alter table public.dive_logs
  add column if not exists water_entry       public.water_entry,
  add column if not exists water_type        public.water_type,
  add column if not exists body_of_water     public.body_of_water,
  add column if not exists surge_strength    public.surge_strength,
  add column if not exists weight_feel       public.weight_feel,
  add column if not exists cylinder_material public.cylinder_material,
  add column if not exists o2_pct            numeric(4, 1)
    check (o2_pct is null or (o2_pct > 0 and o2_pct <= 100)),
  add column if not exists n2_pct            numeric(4, 1)
    check (n2_pct is null or (n2_pct >= 0 and n2_pct <= 100)),
  add column if not exists he_pct            numeric(4, 1)
    check (he_pct is null or (he_pct >= 0 and he_pct <= 100));

comment on column public.dive_logs.water_entry is
  'How the diver got in the water on this dive (shore, boat, liveaboard, other).';
comment on column public.dive_logs.water_type is
  'Salt or fresh water. The site is usually one, but the log records the dive.';
comment on column public.dive_logs.body_of_water is
  'Ocean, sea, lake, quarry, river, spring, other.';
comment on column public.dive_logs.surge_strength is
  'Back-and-forth water movement at the site; current_strength is the flow.';
comment on column public.dive_logs.weight_feel is
  'Whether the lead carried felt right: too light, right, or too heavy.';
comment on column public.dive_logs.cylinder_material is
  'Steel, aluminum or other. Buoyancy characteristics differ, so it is worth recording.';
comment on column public.dive_logs.o2_pct is
  'Oxygen fraction of the breathing gas, percent. Trimix/rebreather logs need it.';
comment on column public.dive_logs.n2_pct is
  'Nitrogen fraction of the breathing gas, percent.';
comment on column public.dive_logs.he_pct is
  'Helium fraction of the breathing gas, percent.';
