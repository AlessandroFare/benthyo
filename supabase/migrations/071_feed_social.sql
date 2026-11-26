-- 071_feed_social.sql
-- Feed interactions and the follow graph. These back the Home feed and the
-- public profile the store panels show: likes, comments (with one level of
-- replies), and followers/following.
--
-- Reads are public because the feed itself is public; writes are always
-- scoped to the signed-in user. Like and comment counts are computed on the
-- client from the rows for the visible posts, so there is no denormalised
-- counter to keep in sync.

-- ---------------------------------------------------------------------------
-- Likes
-- ---------------------------------------------------------------------------

create table if not exists public.feed_post_likes (
  post_id    uuid not null references public.social_feed_posts(id) on delete cascade,
  user_id    uuid not null references public.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

create index if not exists feed_post_likes_post_idx
  on public.feed_post_likes (post_id);
create index if not exists feed_post_likes_user_idx
  on public.feed_post_likes (user_id, created_at desc);

alter table public.feed_post_likes enable row level security;

drop policy if exists feed_post_likes_read on public.feed_post_likes;
create policy feed_post_likes_read
  on public.feed_post_likes for select
  using (true);

drop policy if exists feed_post_likes_own_insert on public.feed_post_likes;
create policy feed_post_likes_own_insert
  on public.feed_post_likes for insert
  with check (auth.uid() = user_id);

drop policy if exists feed_post_likes_own_delete on public.feed_post_likes;
create policy feed_post_likes_own_delete
  on public.feed_post_likes for delete
  using (auth.uid() = user_id);

-- ---------------------------------------------------------------------------
-- Comments (one level of replies: parent_id is null for a top-level comment)
-- ---------------------------------------------------------------------------

create table if not exists public.feed_post_comments (
  id         uuid primary key default gen_random_uuid(),
  post_id    uuid not null references public.social_feed_posts(id) on delete cascade,
  user_id    uuid not null references public.users(id) on delete cascade,
  parent_id  uuid references public.feed_post_comments(id) on delete cascade,
  body       text not null check (char_length(body) between 1 and 1000),
  created_at timestamptz not null default now()
);

create index if not exists feed_post_comments_post_idx
  on public.feed_post_comments (post_id, created_at);
create index if not exists feed_post_comments_parent_idx
  on public.feed_post_comments (parent_id);

alter table public.feed_post_comments enable row level security;

drop policy if exists feed_post_comments_read on public.feed_post_comments;
create policy feed_post_comments_read
  on public.feed_post_comments for select
  using (true);

drop policy if exists feed_post_comments_own_insert on public.feed_post_comments;
create policy feed_post_comments_own_insert
  on public.feed_post_comments for insert
  with check (auth.uid() = user_id);

drop policy if exists feed_post_comments_own_delete on public.feed_post_comments;
create policy feed_post_comments_own_delete
  on public.feed_post_comments for delete
  using (auth.uid() = user_id);

-- ---------------------------------------------------------------------------
-- Follow graph
-- ---------------------------------------------------------------------------

create table if not exists public.user_follows (
  follower_id  uuid not null references public.users(id) on delete cascade,
  following_id uuid not null references public.users(id) on delete cascade,
  created_at   timestamptz not null default now(),
  primary key (follower_id, following_id),
  constraint user_follows_not_self check (follower_id <> following_id)
);

create index if not exists user_follows_following_idx
  on public.user_follows (following_id, created_at desc);
create index if not exists user_follows_follower_idx
  on public.user_follows (follower_id, created_at desc);

alter table public.user_follows enable row level security;

drop policy if exists user_follows_read on public.user_follows;
create policy user_follows_read
  on public.user_follows for select
  using (true);

drop policy if exists user_follows_own_insert on public.user_follows;
create policy user_follows_own_insert
  on public.user_follows for insert
  with check (auth.uid() = follower_id);

drop policy if exists user_follows_own_delete on public.user_follows;
create policy user_follows_own_delete
  on public.user_follows for delete
  using (auth.uid() = follower_id);
