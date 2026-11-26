import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:benthyo/core/offline/guest_dive_drafts.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Map<String, dynamic> draft(String id) => {
        'id': id,
        'dive_date': '2026-11-23',
        'max_depth_m': 18.0,
        'duration_min': 45,
      };

  test('a draft survives a restart and keeps its payload', () async {
    await GuestDiveDrafts.add(draft('a'));
    await GuestDiveDrafts.add(draft('b'));

    final read = await GuestDiveDrafts.read();
    expect(read.map((d) => d['id']), ['a', 'b']);
    expect(read.first['max_depth_m'], 18.0);
  });

  test('adopting drops only the claimed drafts', () async {
    await GuestDiveDrafts.add(draft('a'));
    await GuestDiveDrafts.add(draft('b'));

    await GuestDiveDrafts.remove(['a']);

    expect(
      (await GuestDiveDrafts.read()).map((d) => d['id']),
      ['b'],
    );
  });

  test('claiming the last draft leaves nothing behind', () async {
    await GuestDiveDrafts.add(draft('a'));
    await GuestDiveDrafts.remove(['a']);

    expect(await GuestDiveDrafts.read(), isEmpty);
  });

  test('a corrupt store reads as empty instead of throwing', () async {
    SharedPreferences.setMockInitialValues({
      'guest_dive_drafts': 'not json',
    });

    expect(await GuestDiveDrafts.read(), isEmpty);
  });
}