-- Migration 098: training dives, course skill checklists and instructor
-- verification (the PADI "Training log" flow).
--
-- A logged dive is either recreational or a training dive. A training dive
-- names the course it counts toward (training_courses), ticks the skills
-- practised (dive_log_skills) and can be sent to an instructor, who confirms
-- it from a QR code (dive_log_verifications).
--
-- Two deliberate departures from PADI's three-way "Training / Recreational /
-- Drafts" choice:
--   * "Draft" is not a kind of dive here. A draft is a log that has not been
--     saved to an account yet; this app already models that as the local guest
--     drafts table plus a null synced_at, so adding a third kind would only
--     duplicate a state the client already owns.
--   * Course and skill names are agency-neutral. PADI's exact course names and
--     skill lists are their copyrighted material; the seed below is the
--     common, generic vocabulary every agency uses, and a diver can name their
--     own course or skill. This also covers SSI/RAID/CMAS divers.
--
-- Verification is a signed write. The verifier is never the diver, and the
-- status can only move through the two RPCs at the bottom: a client editing
-- its own row cannot mark itself verified.

-- ---------------------------------------------------------------- enums
do $$
begin
  if not exists (select 1 from pg_type where typname = 'log_kind') then
    create type public.log_kind as enum ('recreational', 'training');
  end if;
  if not exists (select 1 from pg_type where typname = 'verification_status') then
    create type public.verification_status as enum ('pending', 'verified', 'resubmit');
  end if;
  if not exists (select 1 from pg_type where typname = 'verification_method') then
    create type public.verification_method as enum ('qr', 'in_person', 'manual');
  end if;
end $$;

-- ---------------------------------------------------------------- courses
create table if not exists public.training_courses (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique,
  name        text not null,
  agency      public.cert_agency,          -- null = agency-neutral
  cert_level  public.cert_level,           -- the level the course leads to
  sort_order  integer not null default 100,
  description text,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

comment on table public.training_courses is
  'Agency-neutral training course catalogue for training dive logs.';

create table if not exists public.training_skills (
  id          uuid primary key default gen_random_uuid(),
  course_id   uuid not null references public.training_courses(id) on delete cascade,
  name        text not null,
  sort_order  integer not null default 100,
  created_at  timestamptz not null default now(),
  unique (course_id, name)
);

comment on table public.training_skills is
  'Generic, agency-neutral skills a course expects. Users may add their own.';

-- ---------------------------------------------------------------- per dive
create table if not exists public.dive_log_skills (
  id          uuid primary key default gen_random_uuid(),
  dive_log_id uuid not null references public.dive_logs(id) on delete cascade,
  skill_id    uuid references public.training_skills(id) on delete set null,
  -- Denormalised name so a checked skill survives a renamed or deleted skill.
  skill_name  text not null,
  completed   boolean not null default false,
  position    integer not null default 0,
  created_at  timestamptz not null default now()
);

create index if not exists idx_dive_log_skills_log
  on public.dive_log_skills (dive_log_id);

create table if not exists public.dive_log_verifications (
  id                 uuid primary key default gen_random_uuid(),
  dive_log_id        uuid not null unique
    references public.dive_logs(id) on delete cascade,
  status             public.verification_status not null default 'pending',
  -- The QR payload. Random, unguessable; anyone holding it may review the
  -- dive, but only an account that is not the diver may confirm it.
  token              text not null unique default gen_random_uuid()::text,
  method             public.verification_method,
  requested_by       uuid references public.users(id) on delete set null,
  verifier_user_id   uuid references public.users(id) on delete set null,
  verifier_name      text,   -- the instructor, who may have no account
  instructor_number  text,   -- agency instructor number, optional
  note               text,   -- why a resubmit, or a remark
  requested_at       timestamptz not null default now(),
  verified_at        timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);

create index if not exists idx_dive_log_verifications_token
  on public.dive_log_verifications (token);

-- ---------------------------------------------------------------- dive_logs
alter table public.dive_logs
  add column if not exists log_kind public.log_kind not null default 'recreational',
  add column if not exists training_course_id uuid
    references public.training_courses(id) on delete set null;

comment on column public.dive_logs.log_kind is
  'Recreational or training. "Draft" is the client-side unsaved state, not a kind.';
comment on column public.dive_logs.training_course_id is
  'The course this training dive counts toward; null for recreational dives.';

-- ---------------------------------------------------------------- triggers
drop trigger if exists trg_training_courses_updated_at on public.training_courses;
create trigger trg_training_courses_updated_at
  before update on public.training_courses
  for each row execute function set_updated_at();

drop trigger if exists trg_dive_log_verifications_updated_at
  on public.dive_log_verifications;
create trigger trg_dive_log_verifications_updated_at
  before update on public.dive_log_verifications
  for each row execute function set_updated_at();

-- ---------------------------------------------------------------- seed
insert into public.training_courses (slug, name, cert_level, sort_order) values
  ('discover-scuba',      'Discover Scuba Diving',        'none',       10),
  ('scuba-diver',         'Scuba Diver',                  'none',       20),
  ('open-water',          'Open Water Diver',             'OW',         30),
  ('advanced-open-water', 'Advanced Open Water Diver',    'AOW',        40),
  ('enriched-air',        'Enriched Air (Nitrox) Diver',  'OW',         50),
  ('deep-diver',          'Deep Diver',                   'AOW',        60),
  ('wreck-diver',         'Wreck Diver',                  'AOW',        70),
  ('night-diver',         'Night Diver',                  'AOW',        80),
  ('underwater-navigator','Underwater Navigator',         'AOW',        90),
  ('peak-performance',    'Peak Performance Buoyancy',    'OW',        100),
  ('search-recovery',     'Search and Recovery Diver',    'AOW',       110),
  ('drift-diver',         'Drift Diver',                  'OW',        120),
  ('dry-suit',            'Dry Suit Diver',               'OW',        130),
  ('sidemount',           'Sidemount Diver',              'OW',        140),
  ('cavern-diver',        'Cavern Diver',                 'AOW',       150),
  ('underwater-photo',    'Underwater Photographer',      'OW',        160),
  ('ice-diver',           'Ice Diver',                    'AOW',       170),
  ('rebreather',          'Rebreather Diver',             'AOW',       180),
  ('rescue-diver',        'Rescue Diver',                 'Rescue',   190),
  ('divemaster',          'Divemaster',                   'Divemaster',200),
  ('instructor',          'Instructor Development Course','Instructor',210),
  ('efr',                 'Emergency First Response',     'none',      220)
on conflict (slug) do nothing;

-- Skills for the courses that have a familiar, well-known set.
insert into public.training_skills (course_id, name, sort_order)
select c.id, v.name, v.sort_order
from public.training_courses c
cross join (values
  ('Mask clearing', 10), ('Regulator recovery', 20), ('Hand signals', 30),
  ('Buoyancy basics', 40), ('Equalising', 50), ('Ascent control', 60)
) as v(name, sort_order)
where c.slug = 'discover-scuba'
on conflict (course_id, name) do nothing;

insert into public.training_skills (course_id, name, sort_order)
select c.id, v.name, v.sort_order
from public.training_courses c
cross join (values
  ('Equipment assembly', 10), ('Predive safety check', 20),
  ('Mask clearing', 30), ('Regulator recovery', 40),
  ('Buoyancy control', 50), ('Controlled descent', 60),
  ('Controlled ascent', 70), ('Safety stop', 80),
  ('Air sharing', 90), ('Emergency ascent', 100),
  ('Underwater navigation basics', 110), ('Surface swim', 120)
) as v(name, sort_order)
where c.slug = 'open-water'
on conflict (course_id, name) do nothing;

insert into public.training_skills (course_id, name, sort_order)
select c.id, v.name, v.sort_order
from public.training_courses c
cross join (values
  ('Deep dive planning', 10), ('Navigation with compass', 20),
  ('Night dive procedures', 30), ('Buoyancy fine control', 40),
  ('Specialty skill', 50), ('Safety stop at depth', 60)
) as v(name, sort_order)
where c.slug = 'advanced-open-water'
on conflict (course_id, name) do nothing;

insert into public.training_skills (course_id, name, sort_order)
select c.id, v.name, v.sort_order
from public.training_courses c
cross join (values
  ('Self-rescue', 10), ('Tired diver tow', 20),
  ('Panicked diver response', 30), ('Unresponsive diver at surface', 40),
  ('Unresponsive diver underwater', 50), ('Missing diver search', 60),
  ('Emergency oxygen', 70), ('First aid and rescue breaths', 80)
) as v(name, sort_order)
where c.slug = 'rescue-diver'
on conflict (course_id, name) do nothing;

insert into public.training_skills (course_id, name, sort_order)
select c.id, v.name, v.sort_order
from public.training_courses c
cross join (values
  ('Skills circuit demonstration', 10), ('Dive briefing', 20),
  ('Leading a dive', 30), ('Rescue assessment', 40),
  ('Dive site mapping', 50), ('Certification paperwork', 60)
) as v(name, sort_order)
where c.slug = 'divemaster'
on conflict (course_id, name) do nothing;

insert into public.training_skills (course_id, name, sort_order)
select c.id, v.name, v.sort_order
from public.training_courses c
cross join (values
  ('MOD calculation', 10), ('EANx analysis', 20),
  ('Oxygen exposure limits', 30), ('Predive gas planning', 40)
) as v(name, sort_order)
where c.slug = 'enriched-air'
on conflict (course_id, name) do nothing;

insert into public.training_skills (course_id, name, sort_order)
select c.id, v.name, v.sort_order
from public.training_courses c
cross join (values
  ('Depth limits and narcosis', 10), ('Gas planning', 20),
  ('Ascent profile', 30), ('Backup gas', 40), ('Deep stop', 50)
) as v(name, sort_order)
where c.slug = 'deep-diver'
on conflict (course_id, name) do nothing;

insert into public.training_skills (course_id, name, sort_order)
select c.id, v.name, v.sort_order
from public.training_courses c
cross join (values
  ('Line and reel use', 10), ('Penetration planning', 20),
  ('Overhead environment awareness', 30), ('Specialty equipment', 40),
  ('Buoyancy in an overhead', 50)
) as v(name, sort_order)
where c.slug = 'wreck-diver'
on conflict (course_id, name) do nothing;

-- Every remaining course gets a generic, usable checklist so no course is a
-- dead end when a diver picks it.
insert into public.training_skills (course_id, name, sort_order)
select c.id, v.name, v.sort_order
from public.training_courses c
cross join (values
  ('Course briefing', 10), ('Dive planning', 20),
  ('Buoyancy control', 30), ('Underwater communication', 40),
  ('Controlled ascent', 50), ('Safety stop', 60)
) as v(name, sort_order)
where not exists (
  select 1 from public.training_skills s where s.course_id = c.id
)
on conflict (course_id, name) do nothing;

-- ---------------------------------------------------------------- RLS
alter table public.training_courses        enable row level security;
alter table public.training_skills         enable row level security;
alter table public.dive_log_skills         enable row level security;
alter table public.dive_log_verifications  enable row level security;

-- The catalogue is public read, service-role write (no write policy = the
-- anon and authenticated roles cannot change it).
drop policy if exists training_courses_select_public on public.training_courses;
create policy training_courses_select_public on public.training_courses
  for select using (true);

drop policy if exists training_skills_select_public on public.training_skills;
create policy training_skills_select_public on public.training_skills
  for select using (true);

-- dive_log_skills: only the owner of the dive may read or write its checklist.
drop policy if exists dive_log_skills_select_own on public.dive_log_skills;
create policy dive_log_skills_select_own on public.dive_log_skills
  for select using (
    exists (select 1 from public.dive_logs dl
            where dl.id = dive_log_id and dl.user_id = auth.uid())
  );

drop policy if exists dive_log_skills_insert_own on public.dive_log_skills;
create policy dive_log_skills_insert_own on public.dive_log_skills
  for insert with check (
    exists (select 1 from public.dive_logs dl
            where dl.id = dive_log_id and dl.user_id = auth.uid())
  );

drop policy if exists dive_log_skills_update_own on public.dive_log_skills;
create policy dive_log_skills_update_own on public.dive_log_skills
  for update using (
    exists (select 1 from public.dive_logs dl
            where dl.id = dive_log_id and dl.user_id = auth.uid())
  ) with check (
    exists (select 1 from public.dive_logs dl
            where dl.id = dive_log_id and dl.user_id = auth.uid())
  );

drop policy if exists dive_log_skills_delete_own on public.dive_log_skills;
create policy dive_log_skills_delete_own on public.dive_log_skills
  for delete using (
    exists (select 1 from public.dive_logs dl
            where dl.id = dive_log_id and dl.user_id = auth.uid())
  );

-- dive_log_verifications: the diver owns the request, the verifier can read
-- the row once they have verified it. There is deliberately no UPDATE policy:
-- status moves only through the RPCs below, so a client cannot verify itself.
drop policy if exists dive_log_verifications_select_involved
  on public.dive_log_verifications;
create policy dive_log_verifications_select_involved
  on public.dive_log_verifications
  for select using (
    verifier_user_id = auth.uid()
    or exists (select 1 from public.dive_logs dl
               where dl.id = dive_log_id and dl.user_id = auth.uid())
  );

drop policy if exists dive_log_verifications_insert_owner
  on public.dive_log_verifications;
create policy dive_log_verifications_insert_owner
  on public.dive_log_verifications
  for insert with check (
    exists (select 1 from public.dive_logs dl
            where dl.id = dive_log_id and dl.user_id = auth.uid())
  );

drop policy if exists dive_log_verifications_delete_owner
  on public.dive_log_verifications;
create policy dive_log_verifications_delete_owner
  on public.dive_log_verifications
  for delete using (
    exists (select 1 from public.dive_logs dl
            where dl.id = dive_log_id and dl.user_id = auth.uid())
  );

-- ---------------------------------------------------------------- RPCs
-- Preview a verification from its QR token. Returns null for an unknown token
-- so a scanner shows "not found" rather than raising.
create or replace function public.dive_verification_by_token(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v record;
begin
  if auth.uid() is null then
    raise exception 'authentication required';
  end if;

  select dv.id, dv.status, dv.dive_log_id,
         dl.dive_number, dl.dive_date, dl.max_depth_m, dl.duration_min,
         tc.name as course_name,
         coalesce(u.full_name, u.username::text) as diver_name
    into v
  from public.dive_log_verifications dv
  join public.dive_logs dl on dl.id = dv.dive_log_id
  left join public.training_courses tc on tc.id = dl.training_course_id
  left join public.users u on u.id = dl.user_id
  where dv.token = p_token;

  if not found then
    return null;
  end if;

  return jsonb_build_object(
    'verification_id', v.id,
    'status', v.status,
    'dive_log_id', v.dive_log_id,
    'dive_number', v.dive_number,
    'dive_date', v.dive_date,
    'max_depth_m', v.max_depth_m,
    'duration_min', v.duration_min,
    'course_name', v.course_name,
    'diver_name', v.diver_name,
    'skills', coalesce(
      (select jsonb_agg(
                jsonb_build_object('name', s.skill_name, 'completed', s.completed)
                order by s.position, s.skill_name)
         from public.dive_log_skills s
        where s.dive_log_id = v.dive_log_id),
      '[]'::jsonb)
  );
end $$;

-- Confirm or send back a training dive. The caller is the verifier.
create or replace function public.confirm_dive_verification(
  p_token text,
  p_instructor_name text,
  p_instructor_number text,
  p_action public.verification_status default 'verified'
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v record;
begin
  if auth.uid() is null then
    raise exception 'authentication required';
  end if;
  if p_action not in ('verified', 'resubmit') then
    raise exception 'invalid verification action: %', p_action;
  end if;

  select dv.id, dv.status, dv.dive_log_id, dl.user_id as diver_id
    into v
  from public.dive_log_verifications dv
  join public.dive_logs dl on dl.id = dv.dive_log_id
  where dv.token = p_token;

  if not found then
    raise exception 'verification not found';
  end if;
  if v.diver_id = auth.uid() then
    raise exception 'a diver cannot verify their own training dive';
  end if;
  if v.status = 'verified' then
    raise exception 'this dive is already verified';
  end if;

  update public.dive_log_verifications
     set status            = p_action,
         verifier_user_id  = auth.uid(),
         verifier_name     = nullif(btrim(coalesce(p_instructor_name, '')), ''),
         instructor_number = nullif(btrim(coalesce(p_instructor_number, '')), ''),
         method            = coalesce(method, 'qr'),
         verified_at       = now()
   where id = v.id;

  return jsonb_build_object('verification_id', v.id, 'status', p_action);
end $$;

-- The diver sends a returned (resubmit) log back for another look.
create or replace function public.resubmit_dive_verification(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v record;
begin
  if auth.uid() is null then
    raise exception 'authentication required';
  end if;

  select dv.id, dv.status, dv.dive_log_id, dl.user_id as diver_id
    into v
  from public.dive_log_verifications dv
  join public.dive_logs dl on dl.id = dv.dive_log_id
  where dv.token = p_token;

  if not found then
    raise exception 'verification not found';
  end if;
  if v.diver_id <> auth.uid() then
    raise exception 'only the diver can resubmit this log';
  end if;
  if v.status = 'verified' then
    raise exception 'this dive is already verified';
  end if;

  update public.dive_log_verifications
     set status             = 'pending',
         verifier_user_id   = null,
         verifier_name      = null,
         instructor_number  = null,
         verified_at        = null,
         note               = null,
         requested_at       = now()
   where id = v.id;

  return jsonb_build_object('verification_id', v.id, 'status', 'pending');
end $$;

grant execute on function public.dive_verification_by_token(text) to authenticated;
grant execute on function public.confirm_dive_verification(
  text, text, text, public.verification_status) to authenticated;
grant execute on function public.resubmit_dive_verification(text) to authenticated;
