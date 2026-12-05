# Fix: A few counts still print as raw digits

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/format-numbers-for-humans
- **Needs new dependency**: none

## Why

a raw `1234567` is hard to read. Users expect numbers the way their region writes them: `1,234,567` in the US, `1.234.567` in Germany. Every count, price and big number should be displayed that way.

## Where

```dart
// lib/features/challenges/challenges_screen.dart:366 — current
                    '+${entry.newToLifelist} new species',
```

```dart
// lib/features/bookings/booking_create_screen.dart:346 — current
                          '${sea.maxWaveM != null ? ' · waves up to ${sea.maxWaveM!.toStringAsFixed(1)} m' : ''}'
```

Already correct and out of scope: ranks (`#${entry.rank}` is "which one"), coordinates (`toStringAsFixed(5)` in the dive form), and every count already passed through `humanizedCount()`.

## The fix

```dart
// challenges_screen.dart — target
'+${entry.newToLifelist.humanizedCount()} new species',
```

```dart
// booking_create_screen.dart — target
'${sea.maxWaveM != null ? ' · waves up to ${sea.maxWaveM!.humanizedCount(decimalDigits: 1)} m' : ''}'
```

Imports: `../../../core/utils/num_x.dart` in challenges (adjust depth to the file), `../../core/utils/num_x.dart` in booking create.

## Steps

1. Add the `num_x.dart` imports.
2. Apply the two replacements.

## Check it

- `dart analyze` shows no new issues above baseline.
- `grep -c "humanizedCount" lib/features/challenges/challenges_screen.dart` → at least 3 (species counts already use it).
- Manual: in an Italian locale, a "+1.234 new species" chip and "waves up to 1,5 m" read grouped.

## Don't touch

- Ranks, coordinates, tank sizes and depths already formatted through `Units`.
- The `DateFormat` part of the sea line (separate plan).

## STOP if

- Either quote no longer matches.
- A check fails twice.

## When you're done

The last raw counts group by locale like the rest. Open Challenges in Italian to see it.
