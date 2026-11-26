-- 066_user_blocks_and_content_reports.sql
-- App Store guideline 1.2: people must be able to block abusive users and
-- report user-generated content (feed posts, messages, reviews, sightings).

create table if not exists public.user_blocks (
  blocker_id uuid not null references public.users(id) on delete cascade,
  blocked_id uuid not null references public.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  constraint user_blocks_not_self check (blocker_id <> blocked_id)
);

create index if not exists user_blocks_blocked_idx
  on public.user_blocks (blocked_id);

alter table public.user_blocks enable row level security;

drop policy if exists user_blocks_own_read on public.user_blocks;
create policy user_blocks_own_read
  on public.user_blocks for select
  using (auth.uid() = blocker_id or auth.uid() = blocked_id);

drop policy if exists user_blocks_own_insert on public.user_blocks;
create policy user_blocks_own_insert
  on public.user_blocks for insert
  with check (auth.uid() = blocker_id);

drop policy if exists user_blocks_own_delete on public.user_blocks;
create policy user_blocks_own_delete
  on public.user_blocks for delete
  using (auth.uid() = blocker_id);

create table if not exists public.content_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.users(id) on delete cascade,
  target_type text not null
    check (target_type in ('feed_post', 'message', 'review', 'sighting', 'user', 'dive_site')),
  target_id uuid not null,
  reason text not null
    check (reason in ('spam', 'harassment', 'nudity', 'misinformation', 'other')),
  details text check (char_length(details) <= 1000),
  status text not null default 'open'
    check (status in ('open', 'reviewed', 'actioned', 'dismissed')),
  created_at timestamptz not null default now()
);

create index if not exists content_reports_status_idx
  on public.content_reports (status, created_at desc);

alter table public.content_reports enable row level security;

drop policy if exists content_reports_own_insert on public.content_reports;
create policy content_reports_own_insert
  on public.content_reports for insert
  with check (auth.uid() = reporter_id);

drop policy if exists content_reports_own_read on public.content_reports;
create policy content_reports_own_read
  on public.content_reports for select
  using (auth.uid() = reporter_id);

drop policy if exists content_reports_moderator_read on public.content_reports;
create policy content_reports_moderator_read
  on public.content_reports for select
  using (
    exists (
      select 1 from public.users u
      where u.id = auth.uid() and u.taxonomy_expert = true
    )
  );
