# Fix: Long pages have no scrollbar

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/scrollbars
- **Needs new dependency**: none

## Why

On a long list the diver has no idea how far down they are or how much is left: no thumb anywhere in the app, on mobile or in the browser. One app-wide scroll behaviour adds the native scrollbar everywhere it makes sense, without doubling the automatic desktop one (the behaviour below only wraps where Flutter does not already).

## Where

```dart
// lib/main.dart:110-113 — current
    return MaterialApp.router(
      title: 'Benthyo',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
```

`grep -r "scrollBehavior\|buildScrollbar\|Scrollbar(" lib` finds nothing.

## The fix

New file `lib/core/theme/always_scrollbar_behavior.dart` (the article's automatic approach):

```dart
import 'package:material_ui/material_ui.dart';

/// Adds a scrollbar to vertical scrollables on every platform through the
/// app theme. Widgets that must stay thumb-free (PageView, NestedScrollView,
/// editable text, dropdowns) override the inherited behaviour themselves.
class AlwaysScrollbarBehavior extends MaterialScrollBehavior {
  const AlwaysScrollbarBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return Scrollbar(
      controller: details.controller,
      child: child,
    );
  }
}
```

Then set it on the router:

```dart
// lib/main.dart — target
    return MaterialApp.router(
      scrollBehavior: const AlwaysScrollbarBehavior(),
      title: 'Benthyo',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
```

and import `core/theme/always_scrollbar_behavior.dart`.

## Steps

1. Create `lib/core/theme/always_scrollbar_behavior.dart` exactly as above.
2. Add `scrollBehavior: const AlwaysScrollbarBehavior(),` as the first argument of `MaterialApp.router` in `main.dart`.
3. Do not wrap individual lists.

## Check it

- `dart analyze` exits clean.
- `grep -c "AlwaysScrollbarBehavior" lib/main.dart` → 1.
- `grep -c "buildScrollbar" lib/core/theme/always_scrollbar_behavior.dart` → 1.
- Manual: open Settings and drag the list; a thumb appears at the right edge on Android/iOS. On Chrome desktop, only one thumb appears (the automatic one is not doubled). Open the dive-site detail (a `NestedScrollView`) and confirm no broken twin thumb.

## Don't touch

- `NestedScrollView` pages, `PageView` (photo viewer, onboarding), the wheel picker: they opt out by design, and the article lists them.
- Chat: it keeps its own controller and auto-scroll behaviour.
- No new dependency.

## STOP if

- `MaterialApp.router` no longer matches the quote.
- A platform shows two thumbs after the change (report the screen; do not remove the global behaviour without checking the others).
- A check fails twice.

## When you're done

Long pages show a scrollbar thumb. Drag the Settings list.
