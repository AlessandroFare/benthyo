-- 068_dive_type.sql
-- One log table serves scuba, snorkel and freedive sessions. The type tells
-- them apart and lets the log form hide gas fields that do not apply.
-- Existing rows are scuba, which is what they were.

do $$
begin
  if not exists (select 1 from pg_type where typname = 'dive_type') then
    create type public.dive_type as enum ('scuba', 'snorkel', 'freedive');
  end if;
end $$;

alter table public.dive_logs
  add column if not exists dive_type public.dive_type not null default 'scuba';
