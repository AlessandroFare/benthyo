-- Migration 110: the bucket list, pre-departure readiness, and centre stats.
--
-- 1. Saved sites lived in one browser's SharedPreferences. On a new phone the
--    list was gone. `saved_sites` makes it the diver's, not the device's.
-- 2. Before the boat leaves, the centre has to notice that a diver is only
--    open-water for a 35 m wreck, or has not dived since last summer. The
--    roster gets that answer without asking at the desk.
-- 3. Followers and views are only worth having if the centre can see them.

-- ---------------------------------------------------------------------------
-- Bucket list
-- ---------------------------------------------------------------------------

create table if not exists public.saved_sites (
  user_id      uuid not null references public.users(id) on delete cascade,
  dive_site_id uuid not null references public.dive_sites(id) on delete cascade,
  created_at   timestamptz not null default now(),
  primary key (user_id, dive_site_id)
);

create index if not exists saved_sites_site_idx on public.saved_sites (dive_site_id);

alter table public.saved_sites enable row level security;

drop policy if exists "saved read own" on public.saved_sites;
create policy "saved read own"
  on public.saved_sites for select using (user_id = auth.uid());

drop policy if exists "saved insert own" on public.saved_sites;
create policy "saved insert own"
  on public.saved_sites for insert with check (user_id = auth.uid());

drop policy if exists "saved delete own" on public.saved_sites;
create policy "saved delete own"
  on public.saved_sites for delete using (user_id = auth.uid());

create or replace function public.dive_site_save_count(p_site_id uuid)
returns integer
language sql stable security definer
set search_path = public
as $$
  select count(*)::integer from public.saved_sites where dive_site_id = p_site_id;
$$;

grant select, insert, delete on public.saved_sites to authenticated;
grant execute on function public.dive_site_save_count(uuid) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Readiness on the roster
-- ---------------------------------------------------------------------------

create or replace function public.cert_rank(p_level cert_level)
returns integer
language sql immutable
as $$
  select case p_level
    when 'none' then 0
    when 'OW' then 1
    when 'AOW' then 2
    when 'Rescue' then 3
    when 'Divemaster' then 4
    when 'Instructor' then 5
  end;
$$;

create or replace function public.slot_readiness(p_slot_id uuid)
returns table (
  user_id            uuid,
  username           text,
  full_name          text,
  certification_level cert_level,
  total_dives        integer,
  last_dive_date     date,
  days_since_last_dive integer,
  required_level     text,
  cert_ok            boolean,
  rusty              boolean
)
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_slot booking_slots%rowtype;
  v_site dive_sites%rowtype;
  v_required integer;
begin
  select * into v_slot from booking_slots where id = p_slot_id;
  if not found then return; end if;

  if current_setting('role', true) <> 'service_role'
     and not public.is_operator_admin(v_slot.operator_id) then
    raise exception 'Not allowed to read this roster' using errcode = '42501';
  end if;

  if v_slot.dive_site_id is not null then
    select * into v_site from dive_sites where id = v_slot.dive_site_id;
  end if;

  -- Difficulty sets the floor; depth can raise it.
  v_required := case coalesce(v_site.difficulty::text, 'beginner')
    when 'technical' then 4
    when 'advanced'  then 3
    when 'intermediate' then 2
    else 1
  end;
  if coalesce(v_site.depth_max, 0) > 40 then v_required := greatest(v_required, 3); end if;
  if coalesce(v_site.depth_max, 0) > 18 then v_required := greatest(v_required, 2); end if;

  return query
  select
    u.id,
    u.username::text,
    u.full_name,
    u.certification_level,
    u.total_dives,
    l.last_dive,
    case when l.last_dive is null then null else (current_date - l.last_dive) end,
    case v_required when 4 then 'Divemaster' when 3 then 'Rescue'
                    when 2 then 'Advanced Open Water' else 'Open Water' end,
    coalesce(public.cert_rank(u.certification_level), 0) >= v_required,
    (l.last_dive is null or current_date - l.last_dive > 180)
  from public.bookings b
  join public.users u on u.id = b.user_id
  left join lateral (
    select max(d.dive_date) as last_dive
    from public.dive_logs d
    where d.user_id = u.id and d.deleted_at is null
  ) l on true
  where b.slot_id = p_slot_id and b.status <> 'cancelled'
  order by u.full_name nulls last, u.username;
end;
$$;

grant execute on function public.slot_readiness(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Centre stats
-- ---------------------------------------------------------------------------

create or replace function public.operator_stats(p_operator_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_followers integer;
  v_views     integer;
  v_trips     integer;
  v_bookings  integer;
  v_divers    integer;
begin
  if current_setting('role', true) <> 'service_role'
     and not public.is_operator_admin(p_operator_id) then
    raise exception 'Not allowed to read these stats' using errcode = '42501';
  end if;

  select count(*)::integer into v_followers
  from operator_follows where operator_id = p_operator_id;

  select count(*)::integer into v_views
  from operator_page_views
  where operator_id = p_operator_id and viewed_on >= current_date - 30;

  select count(*)::integer into v_trips
  from booking_slots
  where operator_id = p_operator_id and is_active
    and trip_date between current_date and current_date + 30;

  select count(*)::integer, count(distinct user_id)::integer
  into v_bookings, v_divers
  from bookings
  where operator_id = p_operator_id
    and status <> 'cancelled'
    and created_at >= now() - interval '30 days';

  return jsonb_build_object(
    'followers', v_followers,
    'views_30d', v_views,
    'trips_next_30d', v_trips,
    'bookings_30d', v_bookings,
    'divers_30d', v_divers
  );
end;
$$;

grant execute on function public.operator_stats(uuid) to authenticated;