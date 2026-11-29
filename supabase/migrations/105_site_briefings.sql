-- Migration 105: dive-site briefings (entry, exit, mooring, hazards).
--
-- The reason a diver opens Benthyo on the boat is to know where the dive
-- starts and ends. A dive site was only a centroid with a depth: no entry
-- point, no exit, no mooring, no briefing text.
--
-- Coordinates live on the site (language-independent). The text lives in
-- `dive_site_briefings`, one row per language, so a centre can write Italian
-- and English without duplicating the map markers.

alter table public.dive_sites
  add column if not exists entry_lat   double precision,
  add column if not exists entry_lng   double precision,
  add column if not exists exit_lat    double precision,
  add column if not exists exit_lng    double precision,
  add column if not exists mooring_lat double precision,
  add column if not exists mooring_lng double precision;

create table if not exists public.dive_site_briefings (
  dive_site_id  uuid not null references public.dive_sites(id) on delete cascade,
  language      text not null default 'en',
  entry_notes   text,
  exit_notes    text,
  mooring_notes text,
  hazards       text,
  updated_by    uuid references public.users(id) on delete set null,
  updated_at    timestamptz not null default now(),
  primary key (dive_site_id, language),
  constraint dive_site_briefings_language_len check (char_length(language) between 2 and 8)
);

-- A briefing is only editable by someone who actually runs dives there:
-- an admin of a linked operator, or the diver who created the site.
create or replace function public.can_edit_site_briefing(p_site_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select
    exists (
      select 1
      from public.operator_dive_sites ods
      join public.operator_users ou on ou.operator_id = ods.operator_id
      where ods.dive_site_id = p_site_id
        and ou.user_id = auth.uid()
        and ou.role in ('owner', 'admin')
    )
    or exists (
      select 1 from public.dive_sites ds
      where ds.id = p_site_id and ds.created_by = auth.uid()
    );
$$;

alter table public.dive_site_briefings enable row level security;

drop policy if exists "briefings are public" on public.dive_site_briefings;
create policy "briefings are public"
  on public.dive_site_briefings for select
  using (true);

drop policy if exists "operators write briefings" on public.dive_site_briefings;
create policy "operators write briefings"
  on public.dive_site_briefings for insert
  with check (public.can_edit_site_briefing(dive_site_id));

drop policy if exists "operators update briefings" on public.dive_site_briefings;
create policy "operators update briefings"
  on public.dive_site_briefings for update
  using (public.can_edit_site_briefing(dive_site_id))
  with check (public.can_edit_site_briefing(dive_site_id));

drop policy if exists "operators delete briefings" on public.dive_site_briefings;
create policy "operators delete briefings"
  on public.dive_site_briefings for delete
  using (public.can_edit_site_briefing(dive_site_id));

-- Marker coordinates are written through one function, not a broad update
-- policy on dive_sites: an operator may place the entry, exit and mooring,
-- and nothing else on the site row.
create or replace function public.set_site_briefing_points(
  p_site_id uuid,
  p_entry_lat double precision default null,
  p_entry_lng double precision default null,
  p_exit_lat double precision default null,
  p_exit_lng double precision default null,
  p_mooring_lat double precision default null,
  p_mooring_lng double precision default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_site dive_sites%rowtype;
begin
  if not public.can_edit_site_briefing(p_site_id) then
    raise exception 'Not allowed to edit this dive site' using errcode = '42501';
  end if;

  select * into v_site from dive_sites where id = p_site_id and deleted_at is null;
  if not found then
    return jsonb_build_object('error', 'Dive site not found');
  end if;

  -- A marker more than ~11 km from the site is a typo, not a dive plan.
  if (p_entry_lat is not null and (abs(p_entry_lat - st_y(v_site.location::geometry)) > 0.1
      or abs(p_entry_lng - st_x(v_site.location::geometry)) > 0.1))
     or (p_exit_lat is not null and (abs(p_exit_lat - st_y(v_site.location::geometry)) > 0.1
      or abs(p_exit_lng - st_x(v_site.location::geometry)) > 0.1))
     or (p_mooring_lat is not null and (abs(p_mooring_lat - st_y(v_site.location::geometry)) > 0.1
      or abs(p_mooring_lng - st_x(v_site.location::geometry)) > 0.1)) then
    return jsonb_build_object('error', 'Marker is too far from the dive site');
  end if;

  update dive_sites set
    entry_lat = p_entry_lat, entry_lng = p_entry_lng,
    exit_lat = p_exit_lat, exit_lng = p_exit_lng,
    mooring_lat = p_mooring_lat, mooring_lng = p_mooring_lng,
    updated_at = now()
  where id = p_site_id;

  return jsonb_build_object('ok', true);
end;
$$;

grant select on public.dive_site_briefings to anon, authenticated;
grant insert, update, delete on public.dive_site_briefings to authenticated;
grant execute on function public.can_edit_site_briefing(uuid) to authenticated;
grant execute on function public.set_site_briefing_points(uuid, double precision, double precision, double precision, double precision, double precision, double precision) to authenticated;

-- Keep updated_by/updated_at honest without trusting the client.
create or replace function public.touch_site_briefing()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  new.updated_by := auth.uid();
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_touch_site_briefing on public.dive_site_briefings;
create trigger trg_touch_site_briefing
  before insert or update on public.dive_site_briefings
  for each row execute function public.touch_site_briefing();
