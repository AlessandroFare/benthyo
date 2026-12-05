# Fix: Loading, empty and error look different on every screen

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: `app-designer` audit + `feel` audit — state patterns
- **Needs new dependency**: none

## Why

The app owns the right pieces (`AsyncValueWidget`, `EmptyState`, `ShimmerSkeleton`) and still hand-rolls the rest: bare `Center(child: CircularProgressIndicator())` in about a dozen places, error text with no retry, and sections that silently vanish on failure (the wrecks-nearby section does this on purpose — right for context, wrong as a pattern to copy). A diver cannot tell "loading", "empty" and "broken" apart at a glance.

## Where

```dart
// lib/core/widgets/async_value_widget.dart and empty_state.dart exist — the shared pattern
```

Counter-examples to align (verify each at execution time; counts drift):

- Bare spinners: `species_detail_screen.dart` hero (see the image plan), `badge_detail_screen.dart` placeholder, several `loading:` branches building their own `ListView` of spinner rows.
- Silent shrink on error: sections returning `SizedBox.shrink()` from `orElse`/`catch` — correct for optional context (wrecks nearby), wrong for primary content.
- Error without retry: `Text('Could not load …')` rows with no action, where the underlying provider can simply be invalidated.

## The fix

One pattern per state, existing widgets only:

1. **Loading lists:** `ShimmerSkeleton` rows (already the species-browser pattern). Replace bare spinner lists.
2. **Loading images:** flat tile (see `smooth-image-loading.md`), never a spinner.
3. **Empty:** `EmptyState` with icon, title, one-line reason, one action where a next step exists (log a dive, clear filters, identify from photo).
4. **Error (primary content):** friendly one-liner + Retry button that invalidates the provider (`ref.invalidate(...)` + same `ref.watch`). No raw exception text.
5. **Error (optional context):** keep the silent shrink, but add a debug-only `assert` comment so the choice is deliberate in code.

## Steps

1. Inventory `CircularProgressIndicator`, `orElse: () => const SizedBox.shrink()` and error `Text(` sites in `lib/features`.
2. Migrate per screen: species, profile/badges, bookings, trips, operators, social.
3. Keep every section's data call identical; only the state widget changes.

## Check it

- `dart analyze` shows no new issues above baseline; `flutter test` green.
- `grep -rc "CircularProgressIndicator" lib/features --include=*.dart` → only inside shared widgets and true full-screen first loads.
- Manual in airplane mode: species list, bookings and a profile all show the same friendly error with a working Retry; with network back, Retry recovers without leaving the screen.

## Don't touch

- `SpeciesThumb`/contour fallbacks, the offline catalogue behaviour, silent-shrink optional sections (wrecks nearby stays).
- Pull-to-refresh where it exists.

## STOP if

- A screen's provider cannot be invalidated safely (report it; keep its error text).
- A spinner is the *only* honest state (e.g. a modal save) — leave those.
- A check fails twice.

## When you're done

Loading, empty and broken read the same everywhere, and every failure offers the way back. Toggle airplane mode on three different tabs to compare.
