import 'package:flutter_test/flutter_test.dart';

import 'package:benthyo/features/dive_sites/dive_sites_providers.dart';

void main() {
  test('a cached briefing survives the round trip', () {
    const briefing = SiteBriefingData(
      entryNotes: 'Enter off the mooring',
      exitNotes: 'Exit at the ladder',
      mooringNotes: 'Blue buoy',
      hazards: 'Boat traffic',
      entryLat: 38.1,
      entryLng: 15.2,
      exitLat: 38.11,
      exitLng: 15.21,
      mooringLat: 38.12,
      mooringLng: 15.22,
    );

    final back = SiteBriefingData.fromJson(briefing.toJson());

    expect(back.entryNotes, 'Enter off the mooring');
    expect(back.hazards, 'Boat traffic');
    expect(back.entryLat, 38.1);
    expect(back.mooringLng, 15.22);
    expect(back.hasText, isTrue);
    expect(back.isEmpty, isFalse);
  });

  test('an empty briefing is empty', () {
    expect(
      SiteBriefingData.fromJson(const SiteBriefingData().toJson()).isEmpty,
      isTrue,
    );
  });
}