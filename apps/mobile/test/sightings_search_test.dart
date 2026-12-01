import 'package:benthyo/core/models/sighting.dart';
import 'package:benthyo/features/sightings/sightings_providers.dart';
import 'package:flutter_test/flutter_test.dart';

SightingWithDetails sighting(String id, String observedAt) =>
    SightingWithDetails.fromJson({
      'id': id,
      'user_id': '00000000-0000-0000-0000-000000000001',
      'species_id': '00000000-0000-0000-0000-000000000002',
      'observed_at': observedAt,
      'count': 1,
      'behavior_tags': <String>[],
      'photo_urls': <String>[],
      'confidence_level': 'likely',
      'source': 'user',
      'created_at': observedAt,
      'updated_at': observedAt,
    });

void main() {
  test('merges the two searches newest first', () {
    final merged = mergeSightings(
      [
        sighting('a', '2026-01-01T00:00:00Z'),
        sighting('c', '2026-03-01T00:00:00Z'),
        sighting('b', '2026-02-01T00:00:00Z'),
      ],
      limit: 50,
    );
    expect(merged.map((s) => s.id).toList(), ['c', 'b', 'a']);
  });

  test('keeps a sighting found by both species and site only once', () {
    final merged = mergeSightings(
      [
        sighting('a', '2026-01-01T00:00:00Z'),
        sighting('a', '2026-01-01T00:00:00Z'),
      ],
      limit: 50,
    );
    expect(merged.map((s) => s.id).toList(), ['a']);
  });

  test('caps the result at the limit', () {
    final merged = mergeSightings(
      [
        sighting('a', '2026-01-01T00:00:00Z'),
        sighting('b', '2026-02-01T00:00:00Z'),
        sighting('c', '2026-03-01T00:00:00Z'),
      ],
      limit: 2,
    );
    expect(merged.map((s) => s.id).toList(), ['c', 'b']);
  });
}
