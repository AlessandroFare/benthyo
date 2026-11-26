-- 084_review_notifications.sql
-- Moderator decisions reach the diver who asked.
--
-- A site suggestion or a claim on a listing was resolved silently: the submitter
-- only learned the outcome by opening the screen again. The notification spine
-- (080) already covers social events; this adds a `review` type, a sixth switch,
-- and triggers on the two queues that fire when a moderator moves a row off
-- `open`.
--
-- The decision carries no route of its own, so the notice is informational: the
-- diver reads "Your dive site suggestion was approved" here and opens the
-- suggestions screen (or the centre page) to act on it.

-- ---------------------------------------------------------------------------
-- The type and the switch
-- ---------------------------------------------------------------------------

alter table public.notifications
  drop constraint if exists notifications_type_check;
alter table public.notifications
  add constraint notifications_type_check check (type in
    ('like', 'comment', 'reply', 'mention', 'follow', 'post', 'review'));

-- What was decided, and how it ended, so the inbox can say which queue it was.
alter table public.notifications
  add column if not exists subject_kind text
    check (subject_kind is null or subject_kind in ('site', 'claim')),
  add column if not exists subject_id uuid,
  add column if not exists subject_status text;

alter table public.users
  add column if not exists notify_reviews boolean not null default true;

-- One notice per decision, however many times the row is touched afterwards.
create unique index if not exists notifications_review_unique
  on public.notifications (recipient_id, subject_kind, subject_id)
  where type = 'review';

create or replace function public.wants_notification(p_user uuid, p_type text)
returns boolean
language sql stable security definer
set search_path = public, pg_temp
as $$
  select coalesce(
    case p_type
      when 'like'    then u.notify_likes
      when 'comment' then u.notify_comments
      when 'reply'   then u.notify_comments
      when 'mention' then u.notify_mentions
      when 'follow'  then u.notify_follows
      when 'post'    then u.notify_posts
      when 'review'  then u.notify_reviews
      else true
    end, true)
  from public.users u where u.id = p_user
$$;

-- ---------------------------------------------------------------------------
-- The writer
-- ---------------------------------------------------------------------------

create or replace function public.push_notification(
  p_recipient    uuid,
  p_actor        uuid,
  p_type         text,
  p_post         uuid default null,
  p_comment      uuid default null,
  p_subject_kind text default null,
  p_subject      uuid default null,
  p_subject_stat text default null
)
returns void
language plpgsql security definer
set search_path = public, pg_temp
as $$
begin
  if p_recipient is null or p_recipient = p_actor then return; end if;
  if not coalesce(public.wants_notification(p_recipient, p_type), true) then return; end if;
  insert into public.notifications (
    recipient_id, actor_id, type, post_id, comment_id,
    subject_kind, subject_id, subject_status
  )
  values (
    p_recipient, p_actor, p_type, p_post, p_comment,
    p_subject_kind, p_subject, p_subject_stat
  )
  on conflict do nothing;
end $$;

-- A resolved site suggestion notifies the diver who filed it.
create or replace function public.on_site_submission_review()
returns trigger
language plpgsql security definer
set search_path = public, pg_temp
as $$
begin
  perform public.push_notification(
    new.submitter_id, new.reviewer_id, 'review', null, null,
    'site', new.id, new.status::text
  );
  return new;
end $$;

drop trigger if exists site_submission_review_notify on public.site_submissions;
create trigger site_submission_review_notify
  after update on public.site_submissions
  for each row
  when (old.status = 'open' and new.status <> 'open')
  execute function public.on_site_submission_review();

-- A resolved claim notifies the claimant.
create or replace function public.on_operator_claim_review()
returns trigger
language plpgsql security definer
set search_path = public, pg_temp
as $$
begin
  perform public.push_notification(
    new.claimant_id, new.reviewer_id, 'review', null, null,
    'claim', new.id, new.status::text
  );
  return new;
end $$;

drop trigger if exists operator_claim_review_notify on public.operator_claims;
create trigger operator_claim_review_notify
  after update on public.operator_claims
  for each row
  when (old.status = 'open' and new.status <> 'open')
  execute function public.on_operator_claim_review();
