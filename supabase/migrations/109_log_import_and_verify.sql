-- Migration 109: import without duplicates, and let the centre confirm a dive.
--
-- Re-importing the same UDDF/CSV doubled every dive: the import gave each row
-- a fresh UUID and compared nothing. `import_fingerprint` is the stable hash
-- of a dive's identity (when it happened, how deep, how long), unique per
-- diver, so a second import keeps the rows that are new and skips the rest.
--
-- A centre can also confirm a dive happened, which makes the entry in the
-- logbook worth more than a self-reported one. And the GPS points a diver
-- records at entry and exit are what will eventually place the entry and exit
-- markers on a site nobody has briefed yet.

alter table public.dive_logs
  add column if not exists import_fingerprint text,
  add column if not exists import_source      text,
  add column if not exists entry_lat          double precision,
  add column if not exists entry_lng          double precision,
  add column if not exists exit_lat           double precision,
  add column if not exists exit_lng           double precision,
  add column if not exists verified_by_operator_id uuid references public.operators(id) on delete set null,
  add column if not exists verified_at        timestamptz;

create unique index if not exists dive_logs_import_fingerprint
  on public.dive_logs (user_id, import_fingerprint)
  where import_fingerprint is not null and deleted_at is null;

create index if not exists dive_logs_verified_site_idx
  on public.dive_logs (dive_site_id)
  where verified_at is not null and deleted_at is null;

-- A centre confirms a dive that happened on one of its trips.
create or replace function public.verify_dive_log(p_log_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_log dive_logs%rowtype;
begin
  select * into v_log from dive_logs where id = p_log_id and deleted_at is null;
  if not found then
    return jsonb_build_object('error', 'Dive log not found');
  end if;
  if v_log.operator_id is null then
    return jsonb_build_object('error', 'This dive is not linked to a dive centre');
  end if;
  if current_setting('role', true) <> 'service_role'
     and not public.is_operator_admin(v_log.operator_id) then
    raise exception 'Not allowed to verify this dive' using errcode = '42501';
  end if;

  update dive_logs
  set verified_by_operator_id = v_log.operator_id, verified_at = now()
  where id = p_log_id;

  perform public.push_notification(
    v_log.user_id, null, 'booking_verified', null, null,
    'dive_log', v_log.id, 'verified'
  );

  return jsonb_build_object('ok', true, 'verified_at', now());
end;
$$;

-- Where divers actually entered the water at a site, from logs that carry a
-- GPS entry point. The briefing editor offers it as a starting marker.
create or replace function public.suggest_site_entry_point(p_site_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_point record;
begin
  select
    avg(entry_lat) as lat,
    avg(entry_lng) as lng,
    count(*)::integer as n
  into v_point
  from dive_logs
  where dive_site_id = p_site_id
    and entry_lat is not null and entry_lng is not null
    and deleted_at is null;

  if v_point.n = 0 then
    return jsonb_build_object('ok', false, 'count', 0);
  end if;

  return jsonb_build_object('ok', true, 'lat', v_point.lat, 'lng', v_point.lng,
                            'count', v_point.n);
end;
$$;

grant execute on function public.verify_dive_log(uuid) to authenticated;
grant execute on function public.suggest_site_entry_point(uuid) to anon, authenticated;