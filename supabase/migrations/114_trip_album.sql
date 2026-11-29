-- Migration 114: departure album ("trip album").
--
-- After a boat comes back the guide shares one album and every diver on the
-- departure can add their photos to it: a QR on the centre's screen or printed
-- card opens the same page for everyone. One row per photo, keyed by the
-- departure (booking_slots), so it groups exactly the people who were on it.
--
-- Reads are public, like a shared dive log: the fresh link / QR is the only way
-- in and the slot id is a uuid. The album RPC is SECURITY DEFINER so a guest
-- scanning the code reads the album summary and photos without seeing any
-- booking rows through RLS.

CREATE TABLE trip_album_photos (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  slot_id UUID NOT NULL REFERENCES booking_slots(id) ON DELETE CASCADE,
  uploader_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  url TEXT NOT NULL,
  caption TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_trip_album_photos_slot
  ON trip_album_photos (slot_id, created_at DESC);

ALTER TABLE trip_album_photos ENABLE ROW LEVEL SECURITY;

-- Anyone holding the link reads the album (App Store 5.1.1: shared media is
-- public data).
CREATE POLICY trip_album_photos_public_read ON trip_album_photos
  FOR SELECT USING (true);

-- Only someone on the departure, or staff of its centre, adds a photo.
CREATE POLICY trip_album_photos_insert ON trip_album_photos
  FOR INSERT WITH CHECK (
    uploader_id = auth.uid()
    AND (
      EXISTS (
        SELECT 1 FROM bookings b
        WHERE b.slot_id = trip_album_photos.slot_id
          AND b.user_id = auth.uid()
          AND b.status NOT IN ('cancelled', 'refunded')
      )
      OR EXISTS (
        SELECT 1 FROM booking_slots s
        JOIN operator_users ou ON ou.operator_id = s.operator_id
        WHERE s.id = trip_album_photos.slot_id
          AND ou.user_id = auth.uid()
      )
    )
  );

-- The diver removes their own photo; the centre can remove any.
CREATE POLICY trip_album_photos_delete ON trip_album_photos
  FOR DELETE USING (
    uploader_id = auth.uid()
    OR EXISTS (
      SELECT 1 FROM booking_slots s
      JOIN operator_users ou ON ou.operator_id = s.operator_id
      WHERE s.id = trip_album_photos.slot_id
        AND ou.user_id = auth.uid()
    )
  );

-- The public album page: departure summary plus its photos, read in one call by
-- a signed-out visitor.
CREATE OR REPLACE FUNCTION trip_album(p_slot_id UUID)
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT jsonb_build_object(
    'slot_id', s.id,
    'site_name', COALESCE(ds.name, s.site_label, 'Departure'),
    'trip_date', s.trip_date,
    'operator_name', o.name,
    'operator_slug', o.slug,
    'photos', COALESCE(
      (
        SELECT jsonb_agg(
          jsonb_build_object(
            'id', p.id,
            'url', p.url,
            'caption', p.caption,
            'uploader', u.username,
            'created_at', p.created_at
          ) ORDER BY p.created_at
        )
        FROM trip_album_photos p
        LEFT JOIN users u ON u.id = p.uploader_id
        WHERE p.slot_id = s.id
      ),
      '[]'::jsonb
    )
  )
  FROM booking_slots s
  LEFT JOIN dive_sites ds ON ds.id = s.dive_site_id
  LEFT JOIN operators o ON o.id = s.operator_id
  WHERE s.id = p_slot_id;
$$;

GRANT EXECUTE ON FUNCTION trip_album(UUID) TO anon, authenticated;
