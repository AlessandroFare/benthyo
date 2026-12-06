-- 151_site_briefing.sql
--
-- Batch writer for the structured briefing ETL (etl/site-briefing).
--
-- 33k of the 36.7k live dive sites have no description at all, and a few
-- thousand more carry a source label ("reef in Australia", "n/a") instead of
-- one. The ETL composes a factual sentence from columns the row already has
-- (type, depth, access, region, wreck registry data) and writes it once.
--
-- The original text is preserved in metadata.description_original, and
-- metadata.briefing_version marks the row so a re-run never overwrites a
-- briefing or an operator's later edit.

create or replace function public.apply_site_briefings(p_rows jsonb)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
begin
  with rows as (
    select *
    from jsonb_to_recordset(p_rows)
      as x(site_id uuid, description text, original_description text)
  ), updated as (
    update public.dive_sites d
    set description = r.description,
        metadata = coalesce(d.metadata, '{}'::jsonb)
          || jsonb_build_object('briefing_version', 1)
          || case
               when r.original_description is not null
                 then jsonb_build_object('description_original', r.original_description)
               else '{}'::jsonb
             end
    from rows r
    where d.id = r.site_id
      and d.deleted_at is null
      and coalesce(d.metadata ->> 'briefing_version', '') = ''
    returning 1
  )
  select count(*) into v_count from updated;

  return v_count;
end;
$$;

revoke all on function public.apply_site_briefings(jsonb) from public, anon, authenticated;
grant execute on function public.apply_site_briefings(jsonb) to service_role;

comment on function public.apply_site_briefings(jsonb) is
  'Set generated briefings for a batch of dive sites, preserving the old description in metadata.';
