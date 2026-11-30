import 'package:flutter_test/flutter_test.dart';
import 'package:benthyo/features/dive_sites/services/marine_currents_service.dart';

void main() {
  DepartureSea sea({double? wave, double? wind}) => DepartureSea(
        date: DateTime(2026, 11, 30),
        maxWaveM: wave,
        maxWindKmh: wind,
      );

  test('calm water is good', () {
    expect(sea(wave: 0.3, wind: 8).verdict, 'good');
  });

  test('a swell or a fresh breeze makes it choppy', () {
    expect(sea(wave: 0.8, wind: 10).verdict, 'choppy');
    expect(sea(wave: 0.2, wind: 30).verdict, 'choppy');
  });

  test('big waves or a gale are rough', () {
    expect(sea(wave: 1.4, wind: 10).verdict, 'rough');
    expect(sea(wave: 0.2, wind: 45).verdict, 'rough');
  });

  test('no data means no verdict, not a guess', () {
    expect(sea().isEmpty, isTrue);
    expect(sea().verdict, isNull);
  });

  test('the wave threshold is the one that counts, above the wind', () {
    // 1.2 m exactly is the first rough wave, and wind cannot make it calm.
    expect(sea(wave: 1.2, wind: 0).verdict, 'rough');
  });
}
