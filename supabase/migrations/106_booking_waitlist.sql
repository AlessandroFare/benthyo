-- Migration 106: a waitlist per departure.
--
-- A full boat has nowhere to put the next diver, so they close the app and
-- book with the centre on WhatsApp. The seat they wanted is often freed by a
-- cancellation that nobody hears about.
--
-- `booking_waitlist` is one row per diver per slot, oldest first. Cancelling a
-- booking promotes the first waiter into the freed seat, with the same rule
-- `book_slot` uses: free slots are confirmed, paid slots await payment.

create table if not exists public.booking_waitlist (
  id         uuid primary key default gen_random_uuid(),
  slot_id    uuid not null references public.booking_slots(id) on delete cascade,
  user_id    uuid not null references public.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  notified_at timestamptz,
  unique (slot_id, user_id)
);

create index if not exists booking_waitlist_slot_idx
  on public.booking_waitlist (slot_id, created_at);

alter table public.booking_waitlist enable row level security;

drop policy if exists "waitlist read own" on public.booking_waitlist;
create policy "waitlist read own"
  on public.booking_waitlist for select
  using (user_id = auth.uid());

drop policy if exists "waitlist leave own" on public.booking_waitlist;
create policy "waitlist leave own"
  on public.booking_waitlist for delete
  using (user_id = auth.uid());

-- Joining and leaving go through the functions below; there is no insert
-- policy, so the position cannot be forged.

create or replace function public.join_waitlist(p_slot_id uuid, p_user_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_slot     booking_slots%rowtype;
  v_uid      uuid := auth.uid();
  v_position integer;
begin
  if current_setting('role', true) <> 'service_role'
     and v_uid is not null and p_user_id <> v_uid then
    return jsonb_build_object('error', 'Cannot join a waitlist for another user');
  end if;

  select * into v_slot from booking_slots where id = p_slot_id;
  if not found then
    return jsonb_build_object('error', 'Slot not found');
  end if;
  if not v_slot.is_active then
    return jsonb_build_object('error', 'Slot is not active');
  end if;

  if exists (
    select 1 from bookings
    where slot_id = p_slot_id and user_id = p_user_id and status <> 'cancelled'
  ) then
    return jsonb_build_object('error', 'You already have a seat on this departure',
                              'already_booked', true);
  end if;

  if v_slot.booked_count < v_slot.max_capacity then
    return jsonb_build_object('error', 'This departure still has seats',
                              'has_space', true);
  end if;

  insert into booking_waitlist (slot_id, user_id) values (p_slot_id, p_user_id)
  on conflict (slot_id, user_id) do nothing;

  select count(*) into v_position
  from booking_waitlist
  where slot_id = p_slot_id
    and created_at <= (select created_at from booking_waitlist
                       where slot_id = p_slot_id and user_id = p_user_id);

  return jsonb_build_object('ok', true, 'position', v_position);
end;
$$;

create or replace function public.leave_waitlist(p_slot_id uuid, p_user_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  if current_setting('role', true) <> 'service_role'
     and auth.uid() is not null and p_user_id <> auth.uid() then
    return jsonb_build_object('error', 'Cannot leave another user''s waitlist spot');
  end if;

  delete from booking_waitlist
  where slot_id = p_slot_id and user_id = p_user_id;
  return jsonb_build_object('ok', true);
end;
$$;

-- book_slot: say "full" explicitly so the app can offer the waitlist.
create or replace function public.book_slot(
  p_slot_id uuid, p_user_id uuid, p_operator_id uuid,
  p_diver_name text default null, p_diver_email text default null,
  p_diver_phone text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_slot    booking_slots%rowtype;
  v_booking bookings;
  v_uid     uuid := auth.uid();
  v_status  text;
begin
  if current_setting('role', true) <> 'service_role'
     and v_uid is not null and p_user_id <> v_uid then
    return jsonb_build_object('error', 'Cannot book on behalf of another user');
  end if;

  select * into v_slot from booking_slots where id = p_slot_id for update;
  if not found then
    return jsonb_build_object('error', 'Slot not found');
  end if;
  if not v_slot.is_active then
    return jsonb_build_object('error', 'Slot is not active');
  end if;

  if exists (
    select 1 from bookings
    where slot_id = p_slot_id and user_id = p_user_id and status <> 'cancelled'
  ) then
    return jsonb_build_object('error', 'You already have a seat on this departure',
                              'already_booked', true);
  end if;

  if v_slot.booked_count >= v_slot.max_capacity then
    return jsonb_build_object('error', 'Slot is fully booked', 'full', true);
  end if;

  update booking_slots
  set booked_count = booked_count + 1, updated_at = now()
  where id = p_slot_id;

  v_status := case when coalesce(v_slot.price_cents, 0) = 0
                   then 'confirmed' else 'pending_payment' end;

  insert into bookings (
    slot_id, user_id, operator_id, status, price_cents, currency,
    diver_name, diver_email, diver_phone, paid_at
  ) values (
    p_slot_id, p_user_id, v_slot.operator_id, v_status::booking_status,
    v_slot.price_cents, v_slot.currency,
    coalesce(p_diver_name, (select full_name from users where id = p_user_id)),
    p_diver_email, p_diver_phone,
    case when v_status = 'confirmed' then now() else null end
  )
  returning * into v_booking;

  return jsonb_build_object(
    'booking_id', v_booking.id,
    'price_cents', v_booking.price_cents,
    'currency', v_booking.currency,
    'status', v_booking.status
  );
end;
$$;

-- cancel_booking: free the seat, then hand it to the first waiter.
create or replace function public.cancel_booking(p_booking_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_booking  bookings%rowtype;
  v_slot     booking_slots%rowtype;
  v_waiting  booking_waitlist%rowtype;
  v_promoted bookings;
  v_status   text;
begin
  select * into v_booking from bookings where id = p_booking_id;
  if not found then
    return jsonb_build_object('error', 'Booking not found');
  end if;

  if current_setting('role', true) <> 'service_role'
     and v_booking.user_id <> auth.uid()
     and not is_operator_admin(v_booking.operator_id) then
    raise exception 'Not authorized to cancel this booking'
      using errcode = '42501';
  end if;

  update bookings
  set status = 'cancelled', updated_at = now()
  where id = p_booking_id and status in ('pending_payment', 'confirmed')
  returning * into v_booking;

  if not found then
    return jsonb_build_object('error', 'Booking cannot be cancelled');
  end if;

  update booking_slots
  set booked_count = greatest(0, booked_count - 1), updated_at = now()
  where id = v_booking.slot_id
  returning * into v_slot;

  -- First waiter takes the freed seat, under the same payment rule.
  select * into v_waiting
  from booking_waitlist
  where slot_id = v_booking.slot_id
  order by created_at
  limit 1
  for update;

  if found and v_slot.is_active and v_slot.booked_count < v_slot.max_capacity then
    v_status := case when coalesce(v_slot.price_cents, 0) = 0
                     then 'confirmed' else 'pending_payment' end;

    insert into bookings (
      slot_id, user_id, operator_id, status, price_cents, currency,
      diver_name, diver_email, diver_phone, paid_at
    ) values (
      v_slot.id, v_waiting.user_id, v_slot.operator_id, v_status::booking_status,
      v_slot.price_cents, v_slot.currency,
      (select full_name from users where id = v_waiting.user_id),
      null, null,
      case when v_status = 'confirmed' then now() else null end
    )
    returning * into v_promoted;

    update booking_slots
    set booked_count = booked_count + 1, updated_at = now()
    where id = v_slot.id;

    delete from booking_waitlist where id = v_waiting.id;

    perform public.push_notification(
      v_waiting.user_id, null, 'waitlist_promoted', null, null,
      'booking_slot', v_slot.id, v_status
    );
  end if;

  return jsonb_build_object(
    'booking_id', v_booking.id,
    'status', v_booking.status,
    'promoted_booking_id', v_promoted.id
  );
end;
$$;

grant select, delete on public.booking_waitlist to authenticated;
grant execute on function public.join_waitlist(uuid, uuid) to authenticated;
grant execute on function public.leave_waitlist(uuid, uuid) to authenticated;