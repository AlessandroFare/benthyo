import 'package:benthyo/features/bookings/trip_album.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads the album RPC payload', () {
    final album = TripAlbum.fromJson({
      'slot_id': 'slot-1',
      'site_name': 'Ponza Secca',
      'trip_date': '2026-12-12',
      'operator_name': 'Diving Center Ustica',
      'operator_slug': 'diving-center-ustica',
      'photos': [
        {
          'id': 'p1',
          'url': 'https://cdn.example/a.jpg',
          'caption': null,
          'uploader': 'ale',
          'created_at': '2026-12-12T15:00:00Z',
        },
      ],
    });

    expect(album.slotId, 'slot-1');
    expect(album.siteName, 'Ponza Secca');
    expect(album.tripDate, DateTime.parse('2026-12-12'));
    expect(album.photos, hasLength(1));
    expect(album.photos.single.url, 'https://cdn.example/a.jpg');
    expect(album.photos.single.uploader, 'ale');
  });

  test('an empty album has no photos', () {
    final album = TripAlbum.fromJson({
      'slot_id': 'slot-2',
      'site_name': 'Departure',
      'photos': const [],
    });

    expect(album.photos, isEmpty);
    expect(album.tripDate, isNull);
  });
}
