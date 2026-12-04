# Fix: The last rows of a page hide under the system navigation bar

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/safe-area-replacement
- **Needs new dependency**: none

## Why

Pages that scroll to the bottom of the screen (detail pages, forms, settings) end with fixed padding, so on a phone with a gesture bar the last row sits under the system bar. The fix is dynamic bottom space equal to the bar, added after the last item instead of shrinking the list with `SafeArea`.

## Where

The five tab screens (`dive_log_list`, `map`, `profile`, `species_browser`, `trip_list`, `sightings_feed`, `marine_life`) pass `bottomNavigationBar: MainNavigationBar(...)`; the Scaffold already insets their body, so they are out of scope. Bottom sheets and dialogs are out of scope too. Every page below is a full-screen scrollable that currently ends with a fixed value.

All paths are relative to `apps/mobile`.

These have a bottom padding value to replace:

- `lib/features/auth/login_screen.dart:127` — `padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xl, AppSpacing.lg, AppSpacing.xl)`
- `lib/features/profile/profile_setup_screen.dart:85` — `padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xl, AppSpacing.lg, AppSpacing.xl)`
- `lib/features/auth/register_screen.dart:104` — `padding: const EdgeInsets.all(AppSpacing.md)`
- `lib/features/bookings/booking_create_screen.dart:254` — `padding: const EdgeInsets.all(AppSpacing.md)`
- `lib/features/dive_logs/dive_log_detail_screen.dart:169` — `padding: const EdgeInsets.only(bottom: AppSpacing.xl)`
- `lib/features/dive_logs/dive_log_import_screen.dart:245` — `padding: const EdgeInsets.all(AppSpacing.md)`
- `lib/features/dive_logs/quick_log_screen.dart:133` — `padding: const EdgeInsets.all(AppSpacing.lg)`
- `lib/features/dive_logs/training_verification_flow.dart:214` — `padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xl)`
- `lib/features/dive_logs/verify_dive_screen.dart:242` — `padding: const EdgeInsets.only(bottom: AppSpacing.xl)`
- `lib/features/dive_sites/dive_site_detail_screen.dart:138` — `padding: const EdgeInsets.all(AppSpacing.md)`
- `lib/features/dive_sites/dive_site_detail_screen.dart:305` — `padding: const EdgeInsets.all(AppSpacing.md)`
- `lib/features/dive_sites/dive_site_detail_screen.dart:395` — `padding: const EdgeInsets.all(AppSpacing.md)`
- `lib/features/dive_sites/dive_site_detail_screen.dart:515` — `padding: const EdgeInsets.all(AppSpacing.md)`
- `lib/features/dive_sites/saved_sites_screen.dart:39` — `padding: const EdgeInsets.only(bottom: AppSpacing.xl)`
- `lib/features/dive_sites/suggest_site_screen.dart:143` — `padding: const EdgeInsets.all(AppSpacing.md)`
- `lib/features/gear/gear_list_screen.dart:100` — `padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm)`
- `lib/features/life_list/life_list_screen.dart:137` — `padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xl)`
- `lib/features/profile/medical_form_screen.dart:117` — `padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xl)`
- `lib/features/onboarding/onboarding_screen.dart:198` — `padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.lg)`
- `lib/features/marketplace/marketplace_screen.dart:50` — `padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.lg)`
- `lib/features/operators/operator_claim_screen.dart:87` — `padding: const EdgeInsets.all(AppSpacing.md)`
- `lib/features/operators/operator_detail_screen.dart:37` — `padding: const EdgeInsets.all(AppSpacing.md)`
- `lib/features/operators/operator_list_screen.dart:84` — `padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm)`
- `lib/features/profile/badge_detail_screen.dart:40` — `padding: const EdgeInsets.all(AppSpacing.md)`
- `lib/features/profile/certifications_screen.dart:50` — `padding: const EdgeInsets.only(bottom: AppSpacing.xl)`
- `lib/features/profile/public_profile_screen.dart:74` — `padding: const EdgeInsets.all(AppSpacing.md)`
- `lib/features/sightings/add_sighting_screen.dart:227` — `padding: const EdgeInsets.all(AppSpacing.lg)`
- `lib/features/species/species_detail_screen.dart:58` — `padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.xl)`
- `lib/features/species/species_identify_screen.dart:136` — `padding: const EdgeInsets.all(AppSpacing.md)`
- `lib/features/species/species_identify_screen.dart:241` — `padding` set on the inner list (same file, read the block before editing)
- `lib/features/species/species_identify_screen.dart:368` — `padding` set on the inner list (same file)
- `lib/features/species/species_identify_screen.dart:436` — `SingleChildScrollView` without bottom padding
- `lib/features/trips/trip_detail_screen.dart:73` — `padding: const EdgeInsets.only(bottom: AppSpacing.xl)`
- `lib/features/social/messages_screen.dart:202` — `padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm)`
- `lib/features/social/social_feed_screen.dart:60` — `padding: const EdgeInsets.only(bottom: AppSpacing.xxl)`

These have no padding at all:

- `lib/features/bookings/booking_list_screen.dart:34` — `ListView.builder(` with no `padding:`
- `lib/features/bookings/slot_browser_screen.dart:78` — `return ListView(`
- `lib/features/profile/settings_screen.dart:181` — `body: ListView(`
- `lib/features/social/notifications_screen.dart:44` — `ListView.separated(` with no `padding:`
- `lib/features/challenges/challenges_screen.dart:59` — `CustomScrollView(` whose slivers end without bottom space

`lib/features/social/chat_screen.dart:449` is out of scope: the list is inside a `Column` above the composer, which already sits on `SafeArea` (line 545).

## The fix

New file `lib/core/widgets/bottom_padding.dart` (the article's widget, verbatim):

```dart
import 'package:flutter/widgets.dart';

class BottomPadding extends StatelessWidget {
  const BottomPadding({super.key});

  static double of(
    BuildContext context, {
    double minimum = 16,
  }) {
    // Get size of the bottom system bar
    final double viewPadding = MediaQuery.viewPaddingOf(context).bottom;

    // Use the system bar size if it's bigger than the minimum,
    // otherwise fall back to the minimum.
    final double height = viewPadding > minimum ? viewPadding : minimum;

    return height;
  }

  @override
  Widget build(BuildContext context) {
    final double height = of(context);

    // Return a box of that height.
    return SizedBox(height: height);
  }
}
```

For every location above, keep the existing top and sides, and compute only the bottom:

```dart
// Existing all(...) or only(bottom: X)
padding: EdgeInsets.all(AppSpacing.md).copyWith(
  bottom: BottomPadding.of(context, minimum: AppSpacing.md),
),

// Existing fromLTRB(l, t, r, b)
padding: EdgeInsets.fromLTRB(
  AppSpacing.lg,
  AppSpacing.xl,
  AppSpacing.lg,
  BottomPadding.of(context, minimum: AppSpacing.xl),
),

// Existing symmetric(vertical: X)
padding: EdgeInsets.only(
  top: AppSpacing.sm,
  bottom: BottomPadding.of(context, minimum: AppSpacing.sm),
),

// No padding
padding: EdgeInsets.only(bottom: BottomPadding.of(context)),
```

Two mechanical rules:

1. `const` must be removed from the `EdgeInsets` expression at every edited location: `BottomPadding.of(context)` is not a constant.
2. Use `minimum:` equal to the value that was there before (the old bottom value), so a device without a gesture bar keeps the same look.

For `challenges_screen.dart`, append one sliver as the last entry of `slivers:`:

```dart
const SliverToBoxAdapter(child: BottomPadding()),
```

For `species_identify_screen.dart:241` and `:368` the inner lists carry their own padding; use the same `copyWith(bottom: BottomPadding.of(context, minimum: <old bottom>))` shape, and for `:436` add `padding: EdgeInsets.only(bottom: BottomPadding.of(context))` to the `SingleChildScrollView`.

## Steps

1. Create `lib/core/widgets/bottom_padding.dart` exactly as above.
2. Add `import '../../core/widgets/bottom_padding.dart';` (adjust `../` depth per file) to each file listed under "Where".
3. Edit each location with the matching expression above, one file at a time. Keep every other padding value, color and child untouched.
4. For `challenges_screen.dart`, add the `SliverToBoxAdapter` after the last sliver.

## Check it

- `dart analyze` exits clean.
- `grep -c "class BottomPadding" lib/core/widgets/bottom_padding.dart` → 1.
- `grep -c "BottomPadding.of" lib/features/dive_sites/dive_site_detail_screen.dart` → 4.
- `grep -c "BottomPadding.of" lib/features/bookings/booking_create_screen.dart` → 1.
- `grep -c "SliverToBoxAdapter(child: BottomPadding())" lib/features/challenges/challenges_screen.dart` → 1.
- Manual: open a dive site detail on a phone with a gesture bar, scroll to the end: the last card clears the bar. Rotate to a device with a 3-button bar (larger inset) and confirm the gap grows.

## Don't touch

- The five tab screens with `bottomNavigationBar: MainNavigationBar(...)`: the Scaffold insets them already. Adding more padding would double the gap.
- Bottom sheets, dialogs and the chat list.
- No `SafeArea` around any list: it shrinks the viewport and cuts rows as they scroll.
- No new dependency.

## STOP if

- A location's padding line does not match its quote above (the code moved).
- A file already imports a different `BottomPadding` symbol.
- A check fails twice.

## When you're done

The last row of every long page clears the system navigation bar. Open a dive site on a gesture-bar phone and scroll to the end.
