-- Migration 108: follow a dive centre, and hear about the next boat.
--
-- A diver could follow another diver, never a centre. The centre's page was a
-- dead end: no way to be told when a trip opens, so the weekly return visit
-- happened on Facebook or not at all.
--
-- `operator_follows` is that edge. New departures notify followers, a changed
-- or cancelled trip notifies the divers already booked, and the dashboard
-- gets a follower count and daily unique page views.

-- ---------------------------------------------------------------------------
-- New notification types and subjects
-- ---------------------------------------------------------------------------

alter table public.notifications
  drop constraint if exists notifications_type_check;
alter table public.notifications
  add constraint notifications_type_check check (type in
    ('like', 'comment', 'reply', 'mention', 'follow', 'post', 'review',
     'operator_trip', 'waitlist_promoted', 'trip_changed', 'trip_cancelled',
     'booking_verified'));

alter table public.notifications
  drop constraint if exists notifications_subject_kind_check;
alter table public.notifications
  add constraint notifications_subject_kind_check
  check (subject_kind is null or subject_kind in
    ('site', 'claim', 'booking_slot', 'booking', 'dive_log', 'operator'));

-- ---------------------------------------------------------------------------
-- Follow graph
-- ---------------------------------------------------------------------------

create table if not exists public.operator_follows (
  operator_id uuid not null references public.operators(id) on delete cascade,
  user_id     uuid not null references public.users(id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (operator_id, user_id)
);

create index if not exists operator_follows_user_idx
  on public.operator_follows (user_id);

alter table public.operator_follows enable row level security;

drop policy if exists "follows read own" on public.operator_follows;
create policy "follows read own"
  on public.operator_follows for select
  using (user_id = auth.uid());

drop policy if exists "follows insert own" on public.operator_follows;
create policy "follows insert own"
  on public.operator_follows for insert
  with check (user_id = auth.uid());

drop policy if exists "follows delete own" on public.operator_follows;
create policy "follows delete own"
  on public.operator_follows for delete
  using (user_id = auth.uid());

create or replace function public.operator_follower_count(p_operator_id uuid)
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select count(*)::integer from public.operator_follows
  where operator_id = p_operator_id;
$$;

-- ---------------------------------------------------------------------------
-- Daily unique profile views (aggregate only; no per-diver read policy)
-- ---------------------------------------------------------------------------

create table if not exists public.operator_page_views (
  operator_id uuid not null references public.operators(id) on delete cascade,
  viewer_id   uuid references public.users(id) on delete set null,
  viewed_on   date not null default current_date
);

create unique index if not exists operator_page_views_daily
  on public.operator_page_views (operator_id, coalesce(viewer_id, '00000000-0000-0000-0000-000000000000'::uuid), viewed_on);

alter table public.operator_page_views enable row level security;

drop policy if exists "views insert any" on public.operator_page_views;
create policy "views insert any"
  on public.operator_page_views for insert
  with check (viewer_id is null or viewer_id = auth.uid());

grant insert on public.operator_page_views to anon, authenticated;
grant select on public.operator_follows to authenticated;
grant execute on function public.operator_follower_count(uuid) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Writers
-- ---------------------------------------------------------------------------

-- A new departure reaches the centre's followers.
create or replace function public.on_booking_slot_created()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if not new.is_active then return new; end if;

  insert into public.notifications (
    recipient_id, actor_id, type, subject_kind, subject_id
  )
  select f.user_id, null, 'operator_trip', 'booking_slot', new.id
  from public.operator_follows f
  where f.operator_id = new.operator_id
    and coalesce(public.wants_notification(f.user_id, 'operator_trip'), true)
    and not exists (
      select 1 from public.bookings b
      where b.slot_id = new.id and b.user_id = f.user_id and b.status <> 'cancelled'
    )
  on conflict do nothing;

  return new;
end;
$$;

drop trigger if exists booking_slot_created_notify on public.booking_slots;
create trigger booking_slot_created_notify
  after insert on public.booking_slots
  for each row execute function public.on_booking_slot_created();

-- A changed site or a cancelled trip reaches the divers already booked.
create or replace function public.on_booking_slot_changed()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_type text;
begin
  if old.is_active and not new.is_active then
    v_type := 'trip_cancelled';
  elsif old.dive_site_id is distinct from new.dive_site_id
     or old.trip_date is distinct from new.trip_date
     or old.depart_at is distinct from new.depart_at
     or old.meeting_point is distinct from new.meeting_point
     or old.meeting_time is distinct from new.meeting_time then
    v_type := 'trip_changed';
  else
    return new;
  end if;

  insert into public.notifications (
    recipient_id, actor_id, type, subject_kind, subject_id, subject_status
  )
  select b.user_id, null, v_type, 'booking_slot', new.id, new.is_active::text
  from public.bookings b
  where b.slot_id = new.id
    and b.status in ('confirmed', 'checked_in', 'pending_payment')
    and coalesce(public.wants_notification(b.user_id, v_type), true)
  on conflict do nothing;

  return new;
end;
$$;

drop trigger if exists booking_slot_changed_notify on public.booking_slots;
create trigger booking_slot_changed_notify
  after update on public.booking_slots
  for each row execute function public.on_booking_slot_changed();