import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:benthyo/features/dive_sites/site_hero.dart';

void main() {
  group('site hero cascade helpers', () {
    test('satelliteHeroUrl frames the point in a 900x506 export', () {
      final url = satelliteHeroUrl(const LatLng(27.80719, 33.91849));
      expect(url, contains('server.arcgisonline.com'));
      expect(url, contains('World_Imagery/MapServer/export'));
      expect(url, contains('size=900,506'));
      final bbox = Uri.parse(url)
          .queryParameters['bbox']!
          .split(',')
          .map(double.parse)
          .toList();
      expect(bbox[0], lessThan(33.91849));
      expect(bbox[2], greaterThan(33.91849));
      expect(bbox[1], lessThan(27.80719));
      expect(bbox[3], greaterThan(27.80719));
      // Landscape box: longitude span wider than the latitude span.
      expect(bbox[2] - bbox[0], greaterThan(bbox[3] - bbox[1]));
    });

    test('satelliteHeroUrl takes a thumb width for list rows', () {
      final url = satelliteHeroUrl(const LatLng(10, 20), width: 300);
      expect(url, contains('size=300,169'));
    });

    test('satelliteHeroUrl widens the box near the poles', () {
      final polar = satelliteHeroUrl(const LatLng(80, 0));
      final bbox = Uri.parse(polar)
          .queryParameters['bbox']!
          .split(',')
          .map(double.parse)
          .toList();
      // cos(80°) is small, so the longitude span must grow to keep metres.
      expect(bbox[2] - bbox[0], greaterThan(0.05));
    });

    test('firstPhotoUrl reads jsonb lists, text arrays and junk', () {
      expect(firstPhotoUrl(['', 'https://x/a.jpg']), 'https://x/a.jpg');
      expect(firstPhotoUrl(const <String>[]), isNull);
      expect(
        firstPhotoUrl('{"https://x/a.jpg","https://x/b.jpg"}'),
        'https://x/a.jpg',
      );
      expect(firstPhotoUrl(null), isNull);
      expect(firstPhotoUrl(42), isNull);
    });
  });
}
