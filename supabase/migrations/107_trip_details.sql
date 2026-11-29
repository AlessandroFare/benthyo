-- Migration 107: what a diver needs to know before the boat leaves.
--
-- A slot had a date, a price and a seat count. Not where to meet, not when to
-- be there, not when the boat is back, and not what to bring. Centres fill
-- that gap on WhatsApp, which is the habit Benthyo is trying to replace.
--
-- `duplicate_booking_slot` copies a departure's setup into a new date so the
-- weekly trip is two clicks, not a re-typed form.

alter table public.booking_slots
  add column if not exists meeting_point text,
  add column if not exists meeting_time  time,
  add column if not exists return_time   time,
  add column if not exists checklist     jsonb not null default '[]'::jsonb;

alter table public.booking_slots
  drop constraint if exists booking_slots_checklist_is_array;
alter table public.booking_slots
  add constraint booking_slots_checklist_is_array
  check (jsonb_typeof(checklist) = 'array');

create or replace function public.duplicate_booking_slot(
  p_slot_id uuid,
  p_trip_date date default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_slot booking_slots%rowtype;
  v_new  booking_slots%rowtype;
begin
  select * into v_slot from booking_slots where id = p_slot_id;
  if not found then
    return jsonb_build_object('error', 'Slot not found');
  end if;

  if current_setting('role', true) <> 'service_role'
     and not public.is_operator_admin(v_slot.operator_id) then
    raise exception 'Not allowed to duplicate this departure' using errcode = '42501';
  end if;

  insert into booking_slots (
    operator_id, dive_site_id, site_label, trip_date, depart_at,
    boat_id, guide_id, price_cents, currency, max_capacity, booked_count,
    is_active, description, meeting_point, meeting_time, return_time,
    checklist, created_by
  ) values (
    v_slot.operator_id, v_slot.dive_site_id, v_slot.site_label,
    coalesce(p_trip_date, v_slot.trip_date + 7), v_slot.depart_at,
    v_slot.boat_id, v_slot.guide_id, v_slot.price_cents, v_slot.currency,
    v_slot.max_capacity, 0,
    true, v_slot.description, v_slot.meeting_point, v_slot.meeting_time,
    v_slot.return_time, v_slot.checklist, auth.uid()
  )
  returning * into v_new;

  return jsonb_build_object('ok', true, 'slot_id', v_new.id, 'trip_date', v_new.trip_date);
end;
$$;

grant execute on function public.duplicate_booking_slot(uuid, date) to authenticated;