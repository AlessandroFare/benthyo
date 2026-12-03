-- 133_medical_ok_yes_answer.sql
--
-- A "yes" on the medical questionnaire means the diver needs a doctor's
-- clearance; the form is not a self-certification. But both readiness paths
-- treated *any* signed submission in the last 12 months as a valid medical:
--
--   * slot_readiness(): medical_ok = paper expiry OR any recent submission
--     (116:163-167) — a diver who answered YES to epilepsy or a heart condition
--     showed green on the centre's roster.
--   * diver_warnings(): the 'medical' warning was suppressed by any recent
--     submission (116:56-64), so the diver was not warned either.
--
-- Fix: only a submission with `has_yes_answer = false` counts as clearance, and
-- any recent submission with a YES answer overrides a paper expiry (a doctor
-- must sign off). Same signatures and return types as 116.

-- ---------------------------------------------------------------------------
-- diver_warnings: a YES answer is not a clearance.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.diver_warnings(p_user UUID, p_slot UUID)
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT coalesce(jsonb_agg(jsonb_build_object('code', code, 'message', message)), '[]'::jsonb)
  FROM (
    SELECT 'nitrox' AS code, 'Nitrox certification is not on file' AS message
    WHERE EXISTS (SELECT 1 FROM booking_slots s WHERE s.id = p_slot AND s.requires_nitrox)
      AND NOT coalesce((SELECT u.nitrox_certified FROM users u WHERE u.id = p_user), false)
    UNION ALL
    SELECT 'insurance', 'Dive insurance is missing or expired'
    WHERE NOT EXISTS (
      SELECT 1 FROM users u
      WHERE u.id = p_user AND u.insurance_expires_on >= current_date
    )
    UNION ALL
    SELECT 'medical', 'Medical statement is missing or older than 12 months'
    WHERE NOT EXISTS (
      SELECT 1 FROM users u
      WHERE u.id = p_user AND u.medical_expires_on >= current_date
    )
    AND NOT EXISTS (
      SELECT 1 FROM medical_form_submissions m
      WHERE m.user_id = p_user AND m.signed_at > now() - interval '12 months'
        AND m.has_yes_answer = false
    )
  ) checks;
$$;

GRANT EXECUTE ON FUNCTION public.diver_warnings(UUID, UUID) TO authenticated;

-- ---------------------------------------------------------------------------
-- slot_readiness: a YES answer is never medical_ok.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.slot_readiness(p_slot_id UUID)
RETURNS TABLE (
  user_id            UUID,
  username           TEXT,
  full_name          TEXT,
  certification_level cert_level,
  total_dives        INTEGER,
  last_dive_date     DATE,
  days_since_last_dive INTEGER,
  required_level     TEXT,
  cert_ok            BOOLEAN,
  rusty              BOOLEAN,
  participant_kind   TEXT,
  nitrox_required    BOOLEAN,
  nitrox_ok          BOOLEAN,
  insurance_expires_on DATE,
  insurance_ok       BOOLEAN,
  medical_expires_on DATE,
  medical_ok         BOOLEAN,
  diver_phone        TEXT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_slot booking_slots%rowtype;
  v_site dive_sites%rowtype;
  v_required integer;
BEGIN
  SELECT * INTO v_slot FROM booking_slots WHERE id = p_slot_id;
  IF NOT FOUND THEN RETURN; END IF;

  IF current_setting('role', true) <> 'service_role'
     AND NOT public.is_operator_admin(v_slot.operator_id) THEN
    RAISE EXCEPTION 'Not allowed to read this roster' USING errcode = '42501';
  END IF;

  IF v_slot.dive_site_id IS NOT NULL THEN
    SELECT * INTO v_site FROM dive_sites WHERE id = v_slot.dive_site_id;
  END IF;

  v_required := CASE coalesce(v_site.difficulty::text, 'beginner')
    WHEN 'technical' THEN 4
    WHEN 'advanced'  THEN 3
    WHEN 'intermediate' THEN 2
    ELSE 1
  END;
  IF coalesce(v_site.depth_max, 0) > 40 THEN v_required := greatest(v_required, 3); END IF;
  IF coalesce(v_site.depth_max, 0) > 18 THEN v_required := greatest(v_required, 2); END IF;

  RETURN QUERY
  SELECT
    u.id,
    u.username::text,
    u.full_name,
    u.certification_level,
    u.total_dives,
    l.last_dive,
    CASE WHEN l.last_dive IS NULL THEN NULL ELSE (current_date - l.last_dive) END,
    CASE v_required WHEN 4 THEN 'Divemaster' WHEN 3 THEN 'Rescue'
                    WHEN 2 THEN 'Advanced Open Water' ELSE 'Open Water' END,
    -- A baptism or a companion does not need a certification.
    b.participant_kind <> 'diver'
      OR coalesce(public.cert_rank(u.certification_level), 0) >= v_required,
    (l.last_dive IS NULL OR current_date - l.last_dive > 180),
    b.participant_kind,
    v_slot.requires_nitrox,
    (NOT v_slot.requires_nitrox OR b.participant_kind <> 'diver' OR coalesce(u.nitrox_certified, false)),
    u.insurance_expires_on,
    (u.insurance_expires_on IS NOT NULL AND u.insurance_expires_on >= current_date),
    greatest(
      u.medical_expires_on,
      (SELECT max(m.signed_at)::date FROM medical_form_submissions m
       WHERE m.user_id = u.id AND m.signed_at > now() - interval '12 months')
    ),
    -- Clearance requires no YES answer; a recent YES overrides a paper expiry.
    (
      (
        coalesce(u.medical_expires_on >= current_date, false)
        OR EXISTS (SELECT 1 FROM medical_form_submissions m
                   WHERE m.user_id = u.id AND m.signed_at > now() - interval '12 months'
                     AND m.has_yes_answer = false)
      )
      AND NOT EXISTS (SELECT 1 FROM medical_form_submissions m
                      WHERE m.user_id = u.id AND m.signed_at > now() - interval '12 months'
                        AND m.has_yes_answer = true)
    ),
    b.diver_phone
  FROM public.bookings b
  JOIN public.users u ON u.id = b.user_id
  LEFT JOIN LATERAL (
    SELECT max(d.dive_date) AS last_dive
    FROM public.dive_logs d
    WHERE d.user_id = u.id AND d.deleted_at IS NULL
  ) l ON true
  WHERE b.slot_id = p_slot_id AND b.status <> 'cancelled'
  ORDER BY u.full_name NULLS LAST, u.username;
END;
$$;

GRANT EXECUTE ON FUNCTION public.slot_readiness(UUID) TO authenticated;