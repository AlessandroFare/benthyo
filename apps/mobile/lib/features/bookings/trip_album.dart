import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_client.dart';

/// One photo in a departure album.
class TripAlbumPhoto {
  const TripAlbumPhoto({
    required this.id,
    required this.url,
    this.caption,
    this.uploader,
    this.createdAt,
  });

  final String id;
  final String url;
  final String? caption;
  final String? uploader;
  final DateTime? createdAt;

  factory TripAlbumPhoto.fromJson(Map<String, dynamic> json) => TripAlbumPhoto(
        id: json['id'] as String,
        url: json['url'] as String,
        caption: json['caption'] as String?,
        uploader: json['uploader'] as String?,
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      );
}

/// A departure's shared album: the summary plus every photo divers added.
class TripAlbum {
  const TripAlbum({
    required this.slotId,
    required this.siteName,
    this.tripDate,
    this.operatorName,
    this.operatorSlug,
    required this.photos,
  });

  final String slotId;
  final String siteName;
  final DateTime? tripDate;
  final String? operatorName;
  final String? operatorSlug;
  final List<TripAlbumPhoto> photos;

  factory TripAlbum.fromJson(Map<String, dynamic> json) => TripAlbum(
        slotId: json['slot_id'] as String,
        siteName: json['site_name'] as String? ?? 'Departure',
        tripDate: DateTime.tryParse(json['trip_date'] as String? ?? ''),
        operatorName: json['operator_name'] as String?,
        operatorSlug: json['operator_slug'] as String?,
        photos: [
          for (final p in (json['photos'] as List? ?? const []))
            TripAlbumPhoto.fromJson((p as Map).cast<String, dynamic>()),
        ],
      );
}

/// The album for one departure. Read through the `trip_album` RPC so a guest
/// who scanned the QR reads it without an account.
final tripAlbumProvider =
    FutureProvider.family<TripAlbum?, String>((ref, slotId) async {
  final client = ref.watch(supabaseClientProvider);
  final data = await client.rpc<dynamic>(
    'trip_album',
    params: {'p_slot_id': slotId},
  );
  if (data == null) return null;
  return TripAlbum.fromJson((data as Map).cast<String, dynamic>());
});

/// Add one uploaded photo to the album. RLS allows it only for someone on the
/// departure or the centre's staff.
Future<void> addTripAlbumPhoto(String slotId, String url) async {
  final me = supabase.auth.currentUser?.id;
  if (me == null) throw StateError('Sign in to add photos');
  await supabase.from('trip_album_photos').insert({
    'slot_id': slotId,
    'uploader_id': me,
    'url': url,
  });
}

/// Remove a photo: the diver's own, or any as centre staff.
Future<void> deleteTripAlbumPhoto(String id) async {
  await supabase.from('trip_album_photos').delete().eq('id', id);
}
