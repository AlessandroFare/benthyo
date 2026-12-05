# Fix: Drill-down pages still slide on the web

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/web-page-transitions
- **Needs new dependency**: none

## Why

web and desktop are click and open. Mobile slide and zoom transitions between pages look cheap there, so pages should switch with no transition.

## Where

```dart
// lib/core/router/page_transitions.dart:117-127 — current
CustomTransitionPage<T> drillDownPage<T>({
  required LocalKey key,
  required Widget child,
  String? name,
}) {
  return CustomTransitionPage<T>(
    key: key,
    name: name,
    child: child,
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        _sharedAxisHorizontal(
          animation: animation,
          secondaryAnimation: secondaryAnimation,
          child: child,
        ),
  );
}
```

The theme already disables transitions on web (`NoPageTransitionsBuilder` in `main.dart`), but `CustomTransitionPage` bypasses `pageTransitionsTheme`, so site/species/centre drill-downs still animate 300 ms on the web.

## The fix

```dart
import 'package:flutter/foundation.dart' show kIsWeb;

// inside drillDownPage — target
  return CustomTransitionPage<T>(
    key: key,
    name: name,
    child: child,
    transitionDuration: kIsWeb
        ? Duration.zero
        : const Duration(milliseconds: 300),
    reverseTransitionDuration: kIsWeb
        ? Duration.zero
        : const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        kIsWeb
            ? child
            : _sharedAxisHorizontal(
                animation: animation,
                secondaryAnimation: secondaryAnimation,
                child: child,
              ),
  );
```

## Steps

1. Add the import.
2. Apply the replacement.

## Check it

- `dart analyze` shows no new issues above baseline.
- `grep -c "kIsWeb" lib/core/router/page_transitions.dart` → 3.
- `flutter build web --release` succeeds.
- Manual on web: open a species then a site — pages swap instantly. On a phone build the shared-axis slide remains.

## Don't touch

- `FadeUpPageTransitionsBuilder`, `ScaleFadeTransitionsBuilder`, the theme in `main.dart`.
- Route definitions in `app_router.dart`.

## STOP if

- `drillDownPage` no longer matches.
- `kIsWeb` is not available from the import shown.
- A check fails twice.

## When you're done

The web app opens every page instantly, drill-downs included. Click into a site on the web build to see it.
