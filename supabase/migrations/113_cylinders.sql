-- Migration 113: cylinders (tanks) as trackable objects.
--
-- A cylinder carries four facts the log book never tracked: its size, its
-- material, its last hydrostatic test (legal, due again after 5 years) and its
-- last visual inspection (due again after 12 months). A diver keeps their own
-- in gear_items (gear_type = 'tank'); a centre keeps its rental fleet in
-- operator_rental_gear. The same four columns in both, so one card design
-- (and one countdown) serves both.

alter table public.gear_items
  add column if not exists tank_size_l       numeric(5, 1)
    check (tank_size_l is null or tank_size_l > 0),
  add column if not exists cylinder_material public.cylinder_material,
  add column if not exists last_hydro_date   date,
  add column if not exists last_vip_date     date;

alter table public.operator_rental_gear
  add column if not exists tank_size_l       numeric(5, 1)
    check (tank_size_l is null or tank_size_l > 0),
  add column if not exists cylinder_material public.cylinder_material,
  add column if not exists last_hydro_date   date,
  add column if not exists last_vip_date     date;

comment on column public.gear_items.last_hydro_date is
  'Last hydrostatic test. Due again 5 years later; a cylinder past this date '
  'must not be filled.';
comment on column public.gear_items.last_vip_date is
  'Last visual inspection. Due again 12 months later.';

comment on column public.operator_rental_gear.last_hydro_date is
  'Last hydrostatic test on the rental cylinder. Due again 5 years later.';
comment on column public.operator_rental_gear.last_vip_date is
  'Last visual inspection on the rental cylinder. Due again 12 months later.';
