-- 142_gate_site_reviews.sql
--
-- Anyone signed in could review any dive site: the insert policy only checked
-- that user_id = auth.uid(). The catalogue carries ~7,894 scraped operators and
-- 50k sites, so a centre could be reviewed (and defamed) before it ever joined.
--
-- A review now needs a real dive at that site: a dive log with that
-- dive_site_id, or a confirmed/checked-in booking on a departure there. The API
-- writes reviews with the user's JWT, so this policy is the gate; service-role
-- seeds/backfills still bypass RLS by design.

DROP POLICY IF EXISTS site_reviews_insert ON public.site_reviews;
CREATE POLICY site_reviews_insert ON public.site_reviews
  FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = user_id
    AND (
      EXISTS (
        SELECT 1
        FROM public.dive_logs dl
        WHERE dl.user_id = auth.uid()
          AND dl.dive_site_id = public.site_reviews.dive_site_id
          AND dl.deleted_at IS NULL
      )
      OR EXISTS (
        SELECT 1
        FROM public.bookings b
        JOIN public.booking_slots s ON s.id = b.slot_id
        WHERE b.user_id = auth.uid()
          AND s.dive_site_id = public.site_reviews.dive_site_id
          AND b.status IN ('confirmed', 'checked_in')
      )
    )
  );