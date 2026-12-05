# Fix: Screens invent sizes instead of using the scales

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: `app-designer` audit — token drift (style itself unchanged)
- **Needs new dependency**: none

## Why

The theme defines one spacing scale, one radius family and one type scale, but feature screens still hardcode values: 69 literal `fontSize:`s, 14 literal `Color(0x…)`, and ~139 hand-built rounded containers against 2 uses of the shared `OceanCard`. Nothing looks wrong in isolation; together the app slowly stops matching itself.

## Where

Exemplars (the sweep is the plan, not these lines alone):

```dart
// counts at plan time: fontSize literals in lib/features = 69
// e.g. fontSize: 9 and fontSize: 10.5 scattered in booking rows and the nav
```

```dart
// radii: ~139 `BorderRadius.circular` in features vs AppRadius tokens (10/14/18/26)
```

## The fix

No visual change. Three mechanical passes, each verifiable by grep:

1. **Type:** replace literal `fontSize:` in features with the nearest `textTheme` role (`labelSmall`, `labelMedium`, `bodySmall`, `bodyMedium`, `titleSmall`…). Where a one-off size is truly deliberate (the 9 pt date tile, the 10.5 pt nav label), move it into `app_theme.dart` as a named style next to the scale instead of leaving it inline.
2. **Radius:** replace literal radii with `AppRadius.sm/md/lg/xl/full` (nearest token; do not change the rendered radius by more than the token step).
3. **Colour:** replace `Color(0x…)` literals in features with `AppColors` roles; add a role to `AppColors` only when the same literal appears 3+ times.

`OceanCard` adoption is out of scope here (that is the press plan's territory); this plan only aligns numbers.

## Steps

1. Pass 1 type, file by file (`bookings`, `social`, `dive_logs`, `species`, `profile`).
2. Pass 2 radius.
3. Pass 3 colour.
4. After each pass: analyze + test, and screenshot-compare one screen per feature folder (web build screenshots are enough to catch a wrong token).

## Check it

- `dart analyze` shows no new issues above baseline; `flutter test` green.
- `grep -rn "fontSize: [0-9]" lib/features` → only the named exceptions documented in `app_theme.dart`.
- Manual: Settings, a booking row and the nav look pixel-identical before/after (token-for-token substitution).

## Don't touch

- Token values themselves (this is alignment, not a redesign).
- Map/chart-internal sizes where the chart scale is the system.
- `AppDurations` literals in shared widgets (already tokenised where it matters).

## STOP if

- A literal has no near token equivalent (report it instead of forcing the nearest wrong one).
- A substitution changes a rendered size visibly.
- A check fails twice.

## When you're done

The app matches its own scales everywhere; future screens start from tokens. Diff one screen's screenshots before/after.
