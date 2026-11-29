-- Migration 112: a diver sends a training dive to a named instructor.
--
-- The submit screen offers "Verify by QR code": the diver scans the
-- instructor's diver card, and the dive lands addressed to that person instead
-- of to whoever scans it first. The verification row has no UPDATE policy on
-- purpose (status moves only through the RPCs in 098), so the target is set
-- through an RPC too, and it refuses to let the diver name themselves.

create or replace function public.set_verification_instructor(
  p_token text,
  p_instructor_username text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v record;
  i record;
begin
  if auth.uid() is null then
    raise exception 'authentication required';
  end if;
  if p_instructor_username is null or length(trim(p_instructor_username)) = 0 then
    raise exception 'no instructor given';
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
    raise exception 'only the diver can choose the instructor';
  end if;
  if v.status = 'verified' then
    raise exception 'this dive is already verified';
  end if;

  select u.id, coalesce(u.full_name, u.username::text) as name
    into i
  from public.users u
  where u.username = lower(trim(p_instructor_username))
     or u.id::text = trim(p_instructor_username)
  limit 1;

  if not found then
    raise exception 'instructor not found';
  end if;
  if i.id = auth.uid() then
    raise exception 'you cannot verify your own dive';
  end if;

  update public.dive_log_verifications
     set verifier_user_id = i.id,
         verifier_name = i.name,
         method = 'qr'
   where id = v.id;

  return jsonb_build_object('status', v.status, 'verifier_name', i.name);
end $$;

grant execute on function public.set_verification_instructor(text, text)
  to authenticated;