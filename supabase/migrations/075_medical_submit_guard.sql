-- 075_medical_submit_guard.sql
-- `submit_medical_form` is SECURITY DEFINER and takes the diver's id as an
-- argument, and EXECUTE was granted to `authenticated`. So any signed-in
-- client could file (and get back) a medical statement for somebody else by
-- passing their uuid. A caller with a session may only submit for itself; the
-- service role keeps its own path because it has no `auth.uid()`.

create or replace function public.submit_medical_form(
  p_user_id        uuid,
  p_operator_id    uuid,
  p_trip_id        uuid,
  p_template_id    uuid,
  p_answers        jsonb,
  p_has_yes_answer boolean,
  p_signer_name    text
)
returns public.medical_form_submissions
language plpgsql
security definer
set search_path = public
as $$
declare
  v_row public.medical_form_submissions;
begin
  if auth.uid() is not null and p_user_id is distinct from auth.uid() then
    raise exception 'cannot submit a medical form for another diver'
      using errcode = '42501';
  end if;

  if p_operator_id is null then
    insert into public.medical_form_submissions (
      user_id, operator_id, trip_id, template_id, answers,
      has_yes_answer, signer_name
    )
    values (
      p_user_id, null, p_trip_id, p_template_id,
      encrypt_medical_answers_user(p_user_id, p_answers),
      p_has_yes_answer, p_signer_name
    )
    returning * into v_row;
  else
    insert into public.medical_form_submissions (
      user_id, operator_id, trip_id, template_id, answers,
      has_yes_answer, signer_name
    )
    values (
      p_user_id, p_operator_id, p_trip_id, p_template_id,
      encrypt_medical_answers(p_operator_id, p_answers),
      p_has_yes_answer, p_signer_name
    )
    returning * into v_row;
  end if;

  return v_row;
end;
$$;

grant execute on function public.submit_medical_form(
  uuid, uuid, uuid, uuid, jsonb, boolean, text
) to authenticated, service_role;
