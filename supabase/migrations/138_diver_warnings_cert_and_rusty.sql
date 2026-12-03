-- 138_diver_warnings_cert_and_rusty.sql
--
-- The README promises "the diver sees the same warnings the centre sees before
-- the seat is held". It did not: diver_warnings() covered nitrox, insurance and
-- medical, while slot_readiness() also required the certification level against
-- the site's difficulty/depth and flagged a diver "rusty" after 180 days. So an
-- Open Water diver could book a 40 m site with no warning and the centre found
-- out at the dock.
--
-- Add the same two checks to diver_warnings. Same signature and JSONB shape.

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
    UNION ALL
    -- Same ladder as slot_readiness(): site difficulty, raised by depth.
    SELECT 'certification', 'Your certification is below what this site requires'
    WHERE coalesce(
            (SELECT public.cert_rank(u.certification_level) FROM users u WHERE u.id = p_user),
            0
          ) < (
            SELECT greatest(
              CASE coalesce(ds.difficulty::text, 'beginner')
                WHEN 'technical' THEN 4 WHEN 'advanced' THEN 3
                WHEN 'intermediate' THEN 2 ELSE 1 END,
              CASE WHEN coalesce(ds.depth_max, 0) > 40 THEN 3 ELSE 0 END,
              CASE WHEN coalesce(ds.depth_max, 0) > 18 THEN 2 ELSE 0 END
            )
            FROM booking_slots s
            LEFT JOIN dive_sites ds ON ds.id = s.dive_site_id
            WHERE s.id = p_slot
          )
    UNION ALL
    SELECT 'rusty', 'No logged dive in the last 180 days'
    WHERE (
      SELECT max(d.dive_date) FROM dive_logs d
      WHERE d.user_id = p_user AND d.deleted_at IS NULL
    ) IS NULL
    OR (
      SELECT max(d.dive_date) FROM dive_logs d
      WHERE d.user_id = p_user AND d.deleted_at IS NULL
    ) < current_date - 180
  ) checks;
$$;

GRANT EXECUTE ON FUNCTION public.diver_warnings(UUID, UUID) TO authenticated;