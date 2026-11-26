import 'package:flutter_test/flutter_test.dart';

import 'package:benthyo/features/bookings/slot_rows.dart';

void main() {
  test('a slot names its catalogue site', () {
    expect(
      slotSiteName({
        'dive_site': {'name': 'Ponza Secca di Frontone'},
        'site_label': 'Secca',
      }),
      'Ponza Secca di Frontone',
    );
  });

  test('a free-text slot falls back to its label, then a neutral name', () {
    expect(slotSiteName({'site_label': 'Grotta Azzurra'}), 'Grotta Azzurra');
    expect(slotSiteName({'dive_site': null}), 'Dive site');
  });

  test('a zero price reads as free, elsewhere as money', () {
    expect(slotPriceLabel(0, 'eur'), 'Free');
    expect(slotPriceLabel(4500, 'eur'), '\u20AC45.00');
    expect(slotPriceLabel(12000, 'usd'), '\$120.00');
    expect(slotPriceLabel(3000, 'chf'), 'chf 30.00');
  });
}