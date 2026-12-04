# Fix: Five scrollables sit inside a SafeArea

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: flutter-ui-essentials, "Don't wrap a scrollable list with SafeArea"
- **Needs new dependency**: none

## Why

`SafeArea` shrinks the scroll viewport, so rows are cut at the bar instead of sliding under it. The bottom system bar must be handled with dynamic padding at the end of the list.

## Where

- `lib/features/auth/login_screen.dart:122` — `body: SafeArea(` wrapping the `SingleChildScrollView` at `:127`
- `lib/features/auth/register_screen.dart:99` — `body: SafeArea(` wrapping the `SingleChildScrollView` at `:104`
- `lib/features/operators/marketplace_screen.dart:161` — `builder: (ctx) => SafeArea(` wrapping the `SingleChildScrollView` at `:162`
- `lib/features/dive_sites/widgets/site_preview_sheet.dart:55` — `child: SafeArea(` wrapping the `SingleChildScrollView` at `:57`
- `lib/features/dive_sites/widgets/map_layer_sheet.dart:160` — `child: SafeArea(` wrapping the `SingleChildScrollView` at `:161`

## The fix

Add `lib/core/widgets/bottom_padding.dart` (if it does not exist):

```dart
import 'package:flutter/widgets.dart';

class BottomPadding extends StatelessWidget {
  const BottomPadding({super.key});

  static double of(BuildContext context, {double minimum = 16}) {
    final viewPadding = MediaQuery.viewPaddingOf(context).bottom;
    return viewPadding > minimum ? viewPadding : minimum;
  }

  @override
  Widget build(BuildContext context) => SizedBox(height: of(context));
}
```

Remove each `SafeArea` wrapper (keep `top: false` semantics by doing nothing at the top), then give the scroll view a dynamic bottom:

```dart
// login_screen.dart — target
// remove: body: SafeArea(child: ...)
SingleChildScrollView(
  padding: const EdgeInsets.fromLTRB(
    AppSpacing.lg,
    AppSpacing.xl,
    AppSpacing.lg,
    AppSpacing.xl,
  ).copyWith(bottom: BottomPadding.of(context, minimum: AppSpacing.xl)),
  ...

// register_screen.dart — target (old all(AppSpacing.md))
padding: const EdgeInsets.all(AppSpacing.md)
    .copyWith(bottom: BottomPadding.of(context, minimum: AppSpacing.md)),

// marketplace_screen.dart — target (old fromLTRB(lg, 0, lg, lg))
padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg)
    .copyWith(bottom: BottomPadding.of(context, minimum: AppSpacing.lg)),

// site_preview_sheet.dart — target (old fromLTRB(lg, xs, lg, lg))
padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.lg)
    .copyWith(bottom: BottomPadding.of(context, minimum: AppSpacing.lg)),

// map_layer_sheet.dart — target (old fromLTRB(md, sm, md, lg))
padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.lg)
    .copyWith(bottom: BottomPadding.of(context, minimum: AppSpacing.lg)),
```

Remove `const` from the `EdgeInsets` expression. If the existing page already uses the `safe-area-replacement` plan's padding, merge the two: keep one `copyWith`.

## Steps

1. Create `bottom_padding.dart` if missing.
2. In each file, delete the `SafeArea(` open and its matching close, leaving its child in place.
3. Add the `copyWith(bottom: ...)` to the scroll view's padding and import the helper.

## Check it

- `dart analyze` exits clean.
- `grep -c "SafeArea" lib/features/auth/login_screen.dart` → 0.
- `grep -c "SafeArea" lib/features/auth/register_screen.dart` → 0.
- `grep -c "BottomPadding.of" lib/features/dive_sites/widgets/map_layer_sheet.dart` → 1.
- Manual: on a gesture-bar phone, the login page scrolls to the bottom with the last button clear of the bar; the layer sheet's last row does the same.

## Don't touch

- `SafeArea` around the floating nav (`main_navigation.dart`) and the sheets that have no scrollable.
- The `top` handling of the app bars.

## STOP if

- A quoted `SafeArea` is not wrapping a scrollable.
- A file already imports a different `BottomPadding`.

## When you're done

The login, registration, marketplace and sheet pages no longer stop above the system bar. Open login on a gesture-bar phone and scroll to the button.