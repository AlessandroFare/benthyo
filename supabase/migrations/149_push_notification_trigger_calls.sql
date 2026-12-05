-- 149_push_notification_trigger_calls.sql
--
-- push_notification exists twice: a 5-argument original and an 8-argument
-- superset (subject kind/id/stat) added later. Callers that still pass five
-- arguments are now ambiguous (SQLSTATE 42725), which broke every feed like,
-- comment, follow and @mention notification at the trigger level. Point the
-- four legacy callers at the 8-argument overload explicitly; the 5-argument
-- overload stays for any direct RPC callers.

create or replace function public.on_feed_like()
returns trigger
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare author uuid;
begin
  select user_id into author from public.social_feed_posts where id = new.post_id;
  perform public.push_notification(author, new.user_id, 'like', new.post_id, null, null, null, null);
  return new;
end $function$;

create or replace function public.on_feed_comment()
returns trigger
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  post_author   uuid;
  parent_author uuid;
begin
  select user_id into post_author from public.social_feed_posts where id = new.post_id;

  if new.parent_id is null then
    perform public.push_notification(post_author, new.user_id, 'comment', new.post_id, new.id, null, null, null);
  else
    select user_id into parent_author from public.feed_post_comments where id = new.parent_id;
    perform public.push_notification(parent_author, new.user_id, 'reply', new.post_id, new.id, null, null, null);
    if parent_author is distinct from post_author then
      perform public.push_notification(post_author, new.user_id, 'comment', new.post_id, new.id, null, null, null);
    end if;
  end if;

  perform public.notify_mentions(new.body, new.user_id, new.post_id, new.id);
  return new;
end $function$;

create or replace function public.on_user_follow()
returns trigger
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  perform public.push_notification(new.following_id, new.follower_id, 'follow', null, null, null, null, null);
  return new;
end $function$;

create or replace function public.notify_mentions(p_body text, p_actor uuid, p_post uuid, p_comment uuid default null::uuid)
returns void
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  handle text;
  uid    uuid;
begin
  if p_body is null then return; end if;
  for handle in
    select distinct (regexp_matches(p_body, '@([A-Za-z0-9_]{3,30})', 'g'))[1]
  loop
    select id into uid from public.users
      where lower(username) = lower(handle) limit 1;
    if uid is not null then
      perform public.push_notification(uid, p_actor, 'mention', p_post, p_comment, null, null, null);
    end if;
  end loop;
end $function$;
