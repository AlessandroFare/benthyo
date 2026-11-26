import 'package:benthyo/features/dive_sites/dive_sites_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads the centre out of the embedded operator row', () {
    final centre = SiteOperator.fromJson({
      'operator': {
        'id': 'op-1',
        'name': 'Diving Center Ustica',
        'slug': 'diving-center-ustica',
        'operator_type': 'dive_center',
      },
    });

    expect(centre.id, 'op-1');
    expect(centre.name, 'Diving Center Ustica');
    expect(centre.type, 'dive center');
  });

  test('a flat row without the embed still reads', () {
    final centre = SiteOperator.fromJson({
      'id': 'op-2',
      'name': 'Elba Sub',
      'slug': 'elba-sub',
      'operator_type': 'liveaboard',
    });

    expect(centre.name, 'Elba Sub');
    expect(centre.type, 'liveaboard');
  });
}
