# Fix: Counts and prices show as raw digits

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/format-numbers-for-humans
- **Needs new dependency**: none (`intl` is already in `pubspec.yaml`)

## Why

Dive counts, species counts, capacity and prices are built with `'$value'`, so a diver in Italy reads `12345` where they expect `12.345`, and prices print without the grouping or decimal rules of their region. One `num` extension makes every "how much / how many" number locale-aware.

## Where

`grep -r "NumberFormat" lib` finds exactly one use (`sightings_feed_screen.dart:278`); everything below is raw.

```dart
// lib/core/widgets/count_up.dart:31 and :45 — current
    final text = '$value$suffix';
          '$current$suffix',
```

```dart
// lib/features/challenges/challenges_screen.dart:268 and :376 — current
                          '${entry.speciesCount}',
```

```dart
// lib/features/discovery/widgets/buddy_finder_section.dart:98 — current
                '${d.diveCount} dives',
```

```dart
// lib/features/discovery/widgets/prep_card_section.dart:57-58 — current
                '${site['total_dives'] ?? 0} logged dives · '
                '${site['total_species'] ?? 0} species observed',
```

```dart
// lib/features/discovery/widgets/seasonal_forecast_card.dart:47-48 — current
              'Based on ${forecast.totalSightings} community '
              '${forecast.totalSightings == 1 ? 'sighting' : 'sightings'}',
```

```dart
// lib/features/dive_logs/dive_log_detail_screen.dart:791 — current
                    '·${sighting.count}',
```

```dart
// lib/features/dive_logs/dive_log_import_screen.dart:418 — current
              '${dives.length} dive${dives.length == 1 ? '' : 's'} found',
```

```dart
// lib/features/dive_logs/dive_log_list_screen.dart:465 — current
                ? '$count ${count == 1 ? 'dive' : 'dives'}'
```

```dart
// lib/features/dive_sites/dive_site_detail_screen.dart:223-224 and :240 — current
              _Fact('${card.totalDives}', 'dives logged'),
              _Fact('${card.totalSpecies}', 'species recorded'),
                    '${sp.commonName} · ${sp.sightingCount}',
```

```dart
// lib/features/dive_sites/widgets/map_filter_sheet.dart:114, :412, :644 — current
              label: Text('Clear (${_draft.activeCount})'),
                label: '${g.name} · ${g.siteCount}',
              : 'Apply $count filter${count == 1 ? '' : 's'}',
```

```dart
// lib/features/dive_sites/widgets/marker_cluster_layer.dart:386 — current
      final label = '${c.count} $kindPlural. Tap to zoom in.';
```

```dart
// lib/features/gear/gear_list_screen.dart:183 — current
                '${item.divesSinceService} dives since service',
```

```dart
// lib/features/life_list/life_list_screen.dart:155-156 — current
                          '${entry.totalSightings} '
                          '${entry.totalSightings == 1 ? 'sighting' : 'sightings'}',
```

```dart
// lib/features/bookings/booking_create_screen.dart:459 — current
                          '${c.label} · ${c.divesLeft} left',
```

```dart
// lib/features/bookings/slot_rows.dart:17-23 — current
String slotPriceLabel(int cents, String currency) {
  if (cents <= 0) return 'Free';
  final symbol = switch (currency) {
    'eur' => '\u20AC',
    'usd' => '\$',
    'gbp' => '\u00A3',
    _ => '$currency ',
  };
  return '$symbol${(cents / 100).toStringAsFixed(2)}';
}
```

```dart
// lib/features/bookings/slot_rows.dart:170 — current
                        capacityLabel: '${(slot['booked_count'] as num?)?.toInt() ?? 0}/'
```

```dart
// lib/features/operators/marketplace_screen.dart:127 and :202 — current
                            '$currency ${price.toStringAsFixed(0)}',
                    '$currency ${price.toStringAsFixed(0)}',
```

## The fix

New file `lib/core/utils/num_x.dart` (the article's extension, verbatim):

```dart
import 'package:intl/intl.dart';

extension NumX on num {
  String humanizedCount({
    int? decimalDigits,
  }) {
    return NumberFormat.decimalPatternDigits(
      decimalDigits: decimalDigits,
    ).format(this);
  }

  String humanizedCurrency(String code) {
    return NumberFormat.simpleCurrency(
      name: code,
    ).format(this);
  }

  String humanizedCompact() {
    return NumberFormat.compact().format(this);
  }
}
```

Apply it at every location. Keep the surrounding copy and widgets:

```dart
// count_up.dart (both places)
final text = '${value.humanizedCount()}$suffix';
'${current.humanizedCount()}$suffix',

// challenges, buddy finder, prep card, seasonal forecast, dive log detail,
// dive log import, dive log list, dive site facts and species counts,
// map filter, cluster label, gear, life list, booking dives left
'${entry.speciesCount.humanizedCount()}'
'${d.diveCount.humanizedCount()} dives'
'${(site['total_dives'] as num? ?? 0).humanizedCount()} logged dives · '
'${(site['total_species'] as num? ?? 0).humanizedCount()} species observed'
'Based on ${forecast.totalSightings.humanizedCount()} community '
'·${sighting.count.humanizedCount()}'
'${dives.length.humanizedCount()} dive${dives.length == 1 ? '' : 's'} found'
'${count.humanizedCount()} ${count == 1 ? 'dive' : 'dives'}'
_Fact('${card.totalDives.humanizedCount()}', 'dives logged')
_Fact('${card.totalSpecies.humanizedCount()}', 'species recorded')
'${sp.commonName} · ${sp.sightingCount.humanizedCount()}'
'Clear (${_draft.activeCount.humanizedCount()})'
'${g.name} · ${g.siteCount.humanizedCount()}'
'Apply ${count.humanizedCount()} filter${count == 1 ? '' : 's'}'
'${c.count.humanizedCount()} $kindPlural. Tap to zoom in.'
'${item.divesSinceService.humanizedCount()} dives since service'
'${entry.totalSightings.humanizedCount()} '
'${entry.totalSightings == 1 ? 'sighting' : 'sightings'}'
'${c.label} · ${c.divesLeft.humanizedCount()} left'
'${((slot['booked_count'] as num?)?.toInt() ?? 0).humanizedCount()}/'
```

Prices:

```dart
// slot_rows.dart — target (Free stays Free; everything else uses the locale)
String slotPriceLabel(int cents, String currency) {
  if (cents <= 0) return 'Free';
  return (cents / 100).humanizedCurrency(currency.toUpperCase());
}
```

```dart
// marketplace_screen.dart:127 and :202
price.humanizedCurrency(currency.toUpperCase())
```

## Steps

1. Create `lib/core/utils/num_x.dart` exactly as above.
2. Add the import `../../core/utils/num_x.dart` (adjust depth) to each file under "Where".
3. Apply the replacements exactly as quoted, one file at a time.
4. Leave every non-numeric string and every layout untouched.

## Check it

- `dart analyze` exits clean.
- `grep -c "humanizedCount" lib/features/dive_sites/dive_site_detail_screen.dart` → 3.
- `grep -c "humanizedCount" lib/core/widgets/count_up.dart` → 2.
- `grep -c "humanizedCurrency" lib/features/bookings/slot_rows.dart` → 1.
- `grep -c "toStringAsFixed(0)" lib/features/operators/marketplace_screen.dart` → 0.
- Manual: set the phone/browser to Italian and open a dive-site card with 4-digit totals and a booking price; the numbers read `12.345` and `€ 45,00`, not `12345` / `€45.00`.

## Don't touch

- `lib/features/sightings/sightings_feed_screen.dart:278`: already uses `NumberFormat`, leave it.
- IDs, years, depths in metres as measurements, and the `_`-prefixed cache keys: these are "which one", not "how much".
- `units.displayDepth` / `depthRange`: unit conversion with its own formatting, not this rule.
- No new dependency.

## STOP if

- A location no longer matches its quoted expression.
- A value is not a `num` (for example a preformatted `String`): report it, do not parse it by hand.
- A check fails twice.

## When you're done

Counts and prices follow the device locale. Set Italian and open a site with four-digit totals and a booking price.
