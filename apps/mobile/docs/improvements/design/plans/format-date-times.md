# Fix: A few dates still print in one fixed style

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/format-date-times
- **Needs new dependency**: none

## Why

`2016-06-24 14:44:00.000` is what `DateTime` prints, and no user should read a date like that. Show `24 July 2016, 14:44` instead, in the user's language. Most screens already go through `DateTimeX`; booking rows, the sea-state line and BLE sync still build their own formatters.

## Where

```dart
// lib/features/bookings/slot_rows.dart:290 — current
                  '${date != null ? DateFormat.yMMMd().format(date!) : 'Date TBC'}'
```

```dart
// lib/features/bookings/booking_create_screen.dart:344 — current
                          'Sea on ${DateFormat.MMMd().format(tripDate!)}: '
                          '${sea.verdict == 'good' ? 'calm' : sea.verdict == 'choppy' ? 'choppy' : 'rough'}'
                          '${sea.maxWaveM != null ? ' · waves up to ${sea.maxWaveM!.toStringAsFixed(1)} m' : ''}'
```

```dart
// lib/features/dive_logs/ble_sync_screen.dart:152 and :263 — current
    final dateFormat = DateFormat.yMMMd().add_jm();
...
                      subtitle: _lastSyncLabel(d, dateFormat),
```

Deliberately not migrated: calendar tiles that show only a day or only a month (`booking_list_screen.dart:183,188`, `slot_rows.dart:251,256`, `trip_list_screen.dart` tiles) and every backend/export format (`yyyy-MM-dd`, `yyyyMMdd`).

## The fix

Use the existing helper from `lib/core/utils/date_time_x.dart`. Keep `Date TBC`:

```dart
// slot_rows.dart — target, inside the widget that computes `date`
date != null
    ? date!.formattedDate(Localizations.localeOf(context).languageCode)
    : 'Date TBC'
```

```dart
// booking_create_screen.dart — target (the wave height keeps one decimal,
// grouped by locale through humanizedCount)
'Sea on ${tripDate!.formattedWeekdayDate(Localizations.localeOf(context).languageCode)}: '
'${sea.maxWaveM != null ? ' · waves up to ${sea.maxWaveM!.humanizedCount(decimalDigits: 1)} m' : ''}'
```

Import `../../core/utils/date_time_x.dart` and, for the wave height, `../../core/utils/num_x.dart`.

For BLE, delete `dateFormat`, compute `final languageCode = Localizations.localeOf(context).languageCode;` in the same build method, and change `_lastSyncLabel(d, dateFormat)` to `_lastSyncLabel(d, languageCode)` with:

```dart
String _lastSyncLabel(Map<String, dynamic> device, String languageCode) {
  final at = device['last_synced_at'] as String?;
  if (at == null) return 'Not synced yet';
  final parsed = DateTime.tryParse(at);
  if (parsed == null) return 'Not synced yet';
  return parsed.toLocal().formattedDateTime(languageCode);
}
```

Match the existing `_lastSyncLabel` signature/body names when you edit; only the formatting changes.

## Steps

1. Add the imports.
2. Apply the three replacements exactly.
3. Remove any `package:intl/intl.dart` import that becomes unused in those files.

## Check it

- `dart analyze` shows no new issues above the 21-issue baseline.
- `grep -c "DateFormat.yMMMd" lib/features/bookings/slot_rows.dart` → 0.
- `grep -c "formattedDate" lib/features/bookings/booking_create_screen.dart` → 1.
- Manual: open a booking row and the BLE screen; dates read `12 Mar 2026` and `12 March 2026, 09:30`, with "Date TBC" unchanged when a slot has no date.

## Don't touch

- Calendar day/month tiles, backend formats (`bookings_providers`, GATT parsers, CSV/export), `trip_detail_screen.dart:275`.
- Any copy other than the formatted values.

## STOP if

- A quoted line no longer matches.
- `_lastSyncLabel` has a different shape than shown (report its real signature, then adapt only the parameter type).
- A check fails twice.

## When you're done

Booking rows, the sea line and BLE sync show dates in the user's language like the rest of the app. Open a booking and the BLE screen to see it.
