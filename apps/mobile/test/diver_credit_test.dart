import 'package:benthyo/features/bookings/bookings_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a package keeps its remaining dives', () {
    final credit = DiverCredit.fromJson({
      'id': 'c1',
      'label': '10-dive card',
      'kind': 'package',
      'dives_total': 10,
      'dives_used': 4,
      'operator_id': 'op1',
      'expires_at': null,
    });

    expect(credit.divesLeft, 6);
    expect(credit.usable, isTrue);
    expect(credit.operatorId, 'op1');
  });

  test('an expired or spent credit is not usable', () {
    final spent = DiverCredit.fromJson({
      'id': 'c2',
      'label': 'Gift dive',
      'kind': 'voucher',
      'dives_total': 1,
      'dives_used': 1,
    });
    expect(spent.usable, isFalse);

    final expired = DiverCredit.fromJson({
      'id': 'c3',
      'label': 'Old voucher',
      'kind': 'voucher',
      'dives_total': 1,
      'dives_used': 0,
      'expires_at': '2020-01-01',
    });
    expect(expired.usable, isFalse);
  });
}