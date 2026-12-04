# Fix: Dates are formatted in fifty scattered places

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: flutter-ui-essentials, "Format dates for the user's locale"
- **Needs new dependency**: none (`intl` is already in `pubspec.yaml`)

## Why

Every screen builds its own `DateFormat`: `yMMMd` here, `yMMMMd` there, `MMM` and `d` for calendar tiles, `add_jm` for messages. There is no shared helper and no `initializeDateFormatting()`, so formats drift between screens and a locale change cannot reach them. One helper gives every date the same rules.

## Where

The display sites (backend `yyyy-MM-dd`/`yyyyMMdd` calls are out of scope):

- `lib/features/bookings/booking_list_screen.dart:74`, `:173`, `:178`
- `lib/features/bookings/slot_rows.dart:256`, `:261`, `:295`
- `lib/features/bookings/trip_album_screen.dart:213`
- `lib/features/dive_logs/dive_log_detail_screen.dart:87`, `:187`, `:434`, `:597`, `:1296`, `:1320`
- `lib/features/dive_logs/dive_log_import_screen.dart:395-398`
- `lib/features/dive_logs/dive_log_list_screen.dart:98`, `:214`
- `lib/features/dive_logs/quick_log_screen.dart:164`
- `lib/features/dive_logs/verify_dive_screen.dart:237-248`
- `lib/features/gear/gear_list_screen.dart:40`, `:179-199`, `:400`
- `lib/features/life_list/life_list_screen.dart:47`, `:154`
- `lib/features/profile/badge_detail_screen.dart:21`, `:141`
- `lib/features/profile/certifications_screen.dart:18`, `:122-124`
- `lib/features/profile/public_profile_screen.dart:45`, `:396`, `:443`
- `lib/features/social/messages_screen.dart:200`, `:257`
- `lib/features/social/social_feed_screen.dart:393`
- `lib/features/social/widgets/send_dive_sheet.dart:144-146`
- `lib/features/social/widgets/dead_letter_banner.dart:96`
- `lib/features/trips/trip_detail_screen.dart:43`, `:97-98`, `:465`, `:502`, `:551`
- `lib/features/trips/trip_list_screen.dart:19`, `:112-113`, `:154`, `:174`
- `lib/features/sightings/sightings_feed_screen.dart:367`
- `lib/features/challenges/challenges_screen.dart:18`
- `lib/features/insights/ble_sync_screen.dart:152`, `:366`

Leave untouched: `bookings_providers.dart:23`, the GATT parsers (`garmin`, `shearwater`, `suunto`), `dive_csv.dart:87`, `dive_export_service.dart:308`, `trip_detail_screen.dart:275` — all backend/export formats.

## The fix

New file `lib/core/utils/date_time_x.dart` (the skill's extension, verbatim):

```dart
import 'package:intl/intl.dart';

extension DateTimeX on DateTime? {
  String formattedDateTime(String languageCode) {
    if (this == null) return 'N/A';
    return DateFormat('d MMMM yyyy, HH:mm', languageCode).format(this!);
  }

  String formattedDate(String languageCode) {
    if (this == null) return 'N/A';
    return DateFormat('d MMM yyyy', languageCode).format(this!);
  }

  String formattedWeekdayDate(String languageCode) {
    if (this == null) return 'N/A';
    return DateFormat('EEEE, d MMMM', languageCode).format(this!);
  }

  String get formattedTime {
    if (this == null) return 'N/A';
    return DateFormat('HH:mm').format(this!);
  }

  String formattedDayOrDate(String languageCode) {
    if (this == null) return 'N/A';
    if (isToday) return 'Today';
    if (isYesterday) return 'Yesterday';
    return formattedDate(languageCode);
  }

  bool get isToday {
    if (this == null) return false;
    final now = DateTime.now();
    return this!.year == now.year &&
        this!.month == now.month &&
        this!.day == now.day;
  }

  bool get isYesterday {
    if (this == null) return false;
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    return this!.year == yesterday.year &&
        this!.month == yesterday.month &&
        this!.day == yesterday.day;
  }
}
```

In `lib/main.dart`'s `_boot`, initialize the locale data once, in the existing `Future.wait`:

```dart
import 'package:intl/date_symbol_data_local.dart';

await Future.wait([
  initializeDateFormatting(),
  initializeSupabase(),
  // ...
]);
```

In each display site, replace the local formatter:

```dart
// lists: yMMMd
Text(log.diveDate.formattedDate(languageCode))

// details with time: add_jm / Hm
Text(message.sentAt.formattedDateTime(languageCode))
Text(time.formattedTime)

// "planned" dates (weekday matters)
Text(trip.startDate.formattedWeekdayDate(languageCode))
```

where `final languageCode = Localizations.localeOf(context).languageCode;` at the top of the build method. Where a widget has no `BuildContext` (a helper that returns a string), pass the language code in as a parameter instead of reading a global.

Leave the calendar tiles that show only `MMM` or only `d` (`slot_rows.dart:256-261`, `trip_list_screen.dart:272-280`): they are parts of a date badge, not a full date, and the helper's format would not fit.

## Steps

1. Create `date_time_x.dart` and initialize date formatting in `_boot`.
2. Migrate one file at a time, using the mapping above; import the helper in each.
3. Do not touch the backend/export calls listed under "Where".
4. Run `dart analyze` after each file group.

## Check it

- `dart analyze` exits clean.
- `grep -c "formattedDate\|formattedDateTime\|formattedWeekdayDate" lib/features/trips/trip_list_screen.dart` → at least 2.
- `grep -c "DateFormat(" lib/features/trips/trip_list_screen.dart` → 2 (the two calendar-tile formatters only).
- `grep -c "initializeDateFormatting" lib/main.dart` → 1.
- Manual: open a dive log, a booking row, a trip and a message; dates read consistently (`12 Mar 2026`, `12 March 2026, 09:30`, etc.), with no raw ISO string.

## Don't touch

- `bookings_providers.dart:23` and the GATT parsers: backend `yyyy-MM-dd`.
- `dive_export_service.dart`, `dive_csv.dart`: export formats.
- Calendar day/month tiles.

## STOP if

- A formatter sits in a function with no context and no language parameter (add the parameter, do not read a global).
- The app later adds localization delegates: use their locale instead of hardcoding `en`.
- A check fails twice.

## When you're done

Every screen now prints dates through one helper, in the user's language, with the same short and long forms. Open a trip, a dive log and a message to compare.