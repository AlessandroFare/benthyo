import 'package:benthyo/core/models/critter_group.dart';
import 'package:benthyo/core/models/dive_site_filters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a marine-life group counts as an active filter and clears', () {
    const empty = DiveSiteFilters.empty;
    expect(empty.isEmpty, isTrue);

    final sharks = empty.copyWith(critterGroupId: 'group-sharks');
    expect(sharks.isEmpty, isFalse);
    expect(sharks.activeCount, 1);
    expect(sharks.critterGroupId, 'group-sharks');

    expect(sharks.copyWith(clearCritterGroup: true).critterGroupId, isNull);
    expect(sharks.copyWith(clearCritterGroup: true).isEmpty, isTrue);
  });

  test('critter group reads its site count from the aggregate row', () {
    final group = CritterGroup.fromJson(const {
      'id': 'g1',
      'slug': 'sharks',
      'name': 'Sharks',
      'name_it': 'Squali',
      'sort_order': 20,
      'site_count': 178,
    });
    expect(group.slug, 'sharks');
    expect(group.nameIt, 'Squali');
    expect(group.siteCount, 178);
  });
}
