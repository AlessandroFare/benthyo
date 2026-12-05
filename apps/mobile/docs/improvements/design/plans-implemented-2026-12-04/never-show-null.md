# Fix: A missing API value shows as "null" or a blank row

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/never-show-null
- **Needs new dependency**: none

## Why

Values that come back `null`, empty, or as the literal string `"null"` are checked ad hoc with `!= null` or `??`, so a blank name or a literal "null" can reach a label. One shared guard covers all three cases and keeps every screen consistent.

## Where

The app has no shared helper (`grep -r "isUsable\|orPlaceholder" lib` finds nothing). These display sites check only `null`, so an empty string still renders a blank label:

```dart
// lib/features/operators/operator_detail_screen.dart:67 — current
            if (op.description?.trim().isNotEmpty ?? false) ...[
```

```dart
// lib/features/operators/operator_detail_screen.dart:76-79 — current
          if (op.address != null ||
              op.phone != null ||
              op.website != null) ...[
```

```dart
// lib/features/operators/operator_detail_screen.dart:91, 106, 115 — current
              if (op.address != null)
              if (op.phone != null)
              if (op.website != null)
```

```dart
// lib/features/species/species_detail_screen.dart:117, 133, 139 — current
                          if (species.genus != null)
                          if (species.commonName != null)
```

```dart
// lib/features/profile/profile_screen.dart:482 — current
              if (profile.bio != null) ...[
```

And these build a display string from a raw value:

```dart
// lib/features/dive_sites/dive_site_detail_screen.dart:85 — current
                          '${site.region ?? 'Unknown'}  •  ${countryName(site.countryCode)}',
```

```dart
// lib/features/dive_sites/dive_site_detail_screen.dart:335 — current
            '${site.region ?? 'Unknown'} · ${countryName(site.countryCode)}',
```

```dart
// lib/features/bookings/booking_list_screen.dart:40 — current
            final status = b['status'] as String? ?? 'unknown';
```

## The fix

New file `lib/core/utils/string_x.dart` (the article's extension, verbatim):

```dart
extension StringX on String? {
  bool get isUsable {
    return this != null && this!.isNotEmpty && this != 'null';
  }

  String orPlaceholder([String placeholder = '-']) {
    if (!isUsable) return placeholder;

    return this!;
  }
}
```

Replace the guards with the shared check. Keep the `!` where the value is used: the extension does not promote nullability.

```dart
// operator_detail_screen.dart:67
if (op.description?.trim().isUsable) ...[

// operator_detail_screen.dart:76-79
if (op.address.isUsable || op.phone.isUsable || op.website.isUsable) ...[

// operator_detail_screen.dart:91 / 106 / 115
if (op.address.isUsable)
if (op.phone.isUsable)
if (op.website.isUsable)

// species_detail_screen.dart:117 / 133 / 139
if (species.genus.isUsable)
if (species.commonName.isUsable)

// profile_screen.dart:482
if (profile.bio.isUsable) ...[
```

Replace the two region interpolations and the booking status fallback with `orPlaceholder`, keeping their current words:

```dart
// dive_site_detail_screen.dart:85 and :335
'${site.region.orPlaceholder('Unknown')}  •  ${countryName(site.countryCode)}'
'${site.region.orPlaceholder('Unknown')} · ${countryName(site.countryCode)}'

// booking_list_screen.dart:40
final status =
    (b['status'] as String?).orPlaceholder('unknown');
```

Leave deliberate model fallbacks alone, for example `member.name ?? member.username ?? 'Diver'` in `trip_detail_screen.dart:705` and `commonName ?? scientificName ?? 'Unknown'` in `species_api_repository.dart:66`: those always produce a non-empty string.

## Steps

1. Create `lib/core/utils/string_x.dart` exactly as above.
2. Add `import '../../core/utils/string_x.dart';` (adjust depth) to the five files below "Where".
3. Apply the guard replacements exactly as quoted.
4. Do not change the widgets' look, spacing or copy.

## Check it

- `dart analyze` exits clean.
- `grep -c "class StringX\|extension StringX" lib/core/utils/string_x.dart` → 1.
- `grep -c "isUsable" lib/features/operators/operator_detail_screen.dart` → 4 (one description, one combined condition, three field guards minus the combined one = 4 occurrences).
- `grep -c "orPlaceholder" lib/features/dive_sites/dive_site_detail_screen.dart` → 2.
- Manual: open a centre whose OSM row has no website and an empty phone tag; the contact block no longer shows a blank row. Open a site with `region` empty; the header reads `-` instead of an empty gap.

## Don't touch

- `public_profile_providers.dart:38`, `species_api_repository.dart:66`, `trip_detail_screen.dart:705`: these fallbacks guarantee a name, they are not display leaks.
- The `?? 'metric'`/cache-key fallbacks in providers and filters: not display text.
- No new dependency.

## STOP if

- A guard in "Where" no longer matches its quote.
- The analyzer turns a `!` into an error (promotion changed) — report the line instead of guessing a new type.
- A check fails twice.

## When you're done

Empty or missing API values read as a dash or hide their row. Open a centre with no website or phone.
