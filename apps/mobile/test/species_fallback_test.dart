import 'package:flutter_test/flutter_test.dart';

import 'package:benthyo/core/models/species.dart';

Species _species({
  String scientificName = 'Chromis retrofasciata',
  String? imageUrl,
  Map<String, dynamic> metadata = const {},
}) {
  return Species.fromJson({
    'id': '00000000-0000-0000-0000-000000000001',
    'scientific_name': scientificName,
    'conservation_status': 'least_concern',
    'image_url': imageUrl,
    'metadata': metadata,
    'created_at': '2026-01-01T00:00:00Z',
    'updated_at': '2026-01-01T00:00:00Z',
  });
}

void main() {
  group('species photo fallback chain', () {
    test('own photo wins over congener', () {
      final s = _species(
        imageUrl: 'https://x/own.jpg',
        metadata: {'congener_image_url': 'https://x/cousin.jpg'},
      );
      expect(s.displayImageUrl, 'https://x/own.jpg');
      expect(s.isCongenerPhoto, isFalse);
    });

    test('congener shows only when the own photo is missing', () {
      final s = _species(
        metadata: {
          'congener_image_url': 'https://x/cousin.jpg',
          'congener_name': 'Chromis chromis',
        },
      );
      expect(s.displayImageUrl, 'https://x/cousin.jpg');
      expect(s.isCongenerPhoto, isTrue);
      expect(s.congenerName, 'Chromis chromis');
    });

    test('no photo and no congener stays null for the generated thumb', () {
      final s = _species(metadata: {'congener_image_url': ''});
      expect(s.displayImageUrl, isNull);
      expect(s.isCongenerPhoto, isFalse);
    });

    test('binomialInitials takes genus + epithet initials', () {
      expect(_species().binomialInitials, 'CR');
      expect(_species(scientificName: 'Torpedo').binomialInitials, 'T');
      expect(
        _species(scientificName: 'Holothuria (Lessonothuria) pardalis')
            .binomialInitials,
        'HP',
      );
    });
  });
}
