-- Migration 111: a full departure is still visible, and the centre can see its waitlist.
--
-- 047 hid a slot the moment it filled (`booked_count < max_capacity`), so a
-- diver could not even find the boat to ask for a place, and the waitlist had
-- nowhere to be joined from. Capacity is not a secret; only the inner working
-- of the booking is.

drop policy if exists booking_slots_select on public.booking_slots;
create policy booking_slots_select on public.booking_slots
  for select using (
    is_operator_member(operator_id)
    or is_active
  );

drop policy if exists "waitlist read operator" on public.booking_waitlist;
create policy "waitlist read operator"
  on public.booking_waitlist for select
  using (
    exists (
      select 1 from public.booking_slots s
      where s.id = slot_id and is_operator_member(s.operator_id)
    )
  );

-- The dashboard reads the waitlist joined to the diver's name and level.
grant select on public.booking_waitlist to authenticated;