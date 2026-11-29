import 'package:flutter_test/flutter_test.dart';

import 'package:benthyo/features/gear/gear_providers.dart';

GearItem _tank({required DateTime? hydro, required DateTime? vip}) =>
    GearItem.fromJson({
      'id': 'g1',
      'name': '12L steel',
      'gear_type': 'tank',
      'tank_size_l': 12,
      'cylinder_material': 'steel',
      'last_hydro_date': hydro?.toIso8601String(),
      'last_vip_date': vip?.toIso8601String(),
    });

void main() {
  final now = DateTime.now();

  test('a cylinder past its hydro test is due', () {
    expect(
      _tank(
        hydro: DateTime(now.year - 6, now.month, 1),
        vip: DateTime(now.year, now.month - 1, 1),
      ).isDue,
      isTrue,
    );
  });

  test('a cylinder tested this year is not due', () {
    expect(
      _tank(
        hydro: DateTime(now.year - 1, now.month, 1),
        vip: DateTime(now.year, now.month - 1, 1),
      ).isDue,
      isFalse,
    );
  });

  test('a cylinder with a stale visual inspection is due', () {
    expect(
      _tank(
        hydro: DateTime(now.year - 1, now.month, 1),
        vip: DateTime(now.year - 2, now.month, 1),
      ).isDue,
      isTrue,
    );
  });

  test('hydro is due five years after the last test', () {
    final item = _tank(hydro: DateTime(2020, 6, 15), vip: null);
    expect(item.hydroDueDate, DateTime(2025, 6, 15));
    expect(item.vipDueDate, isNull);
    expect(item.tankSizeL, 12);
    expect(item.cylinderMaterial, 'steel');
  });
}
