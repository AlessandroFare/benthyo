# Fix: The web app slides pages like a phone

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/web-page-transitions
- **Needs new dependency**: none

## Why

On the web (and desktop) a page should open instantly, the way a link does. The app applies its mobile fade-and-lift builder to every platform, so every navigation on `benthyo-app.pages.dev` animates like a phone and feels out of place.

## Where

```dart
// lib/main.dart:88-95 — light theme, current
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: FadeUpPageTransitionsBuilder(),
          TargetPlatform.android: FadeUpPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeUpPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpPageTransitionsBuilder(),
        },
      ),
```

```dart
// lib/main.dart:99-107 — dark theme, current
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: FadeUpPageTransitionsBuilder(),
          TargetPlatform.android: FadeUpPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeUpPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpPageTransitionsBuilder(),
        },
      ),
```

`lib/core/router/page_transitions.dart` has `FadeUpPageTransitionsBuilder` and no no-op builder.

## The fix

1. Add the article's no-op builder to `lib/core/router/page_transitions.dart`:

```dart
/// Web and desktop switch instantly; transitions belong to touch platforms.
class NoPageTransitionsBuilder extends PageTransitionsBuilder {
  const NoPageTransitionsBuilder();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}
```

2. In `lib/main.dart`, import `package:flutter/foundation.dart` for `kIsWeb` and use the builder per platform in **both** theme blocks:

```dart
// lib/main.dart — target, identical in lightTheme and darkTheme
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: kIsWeb
              ? const NoPageTransitionsBuilder()
              : const FadeUpPageTransitionsBuilder(),
          TargetPlatform.android: kIsWeb
              ? const NoPageTransitionsBuilder()
              : const FadeUpPageTransitionsBuilder(),
          TargetPlatform.macOS: const NoPageTransitionsBuilder(),
          TargetPlatform.windows: const NoPageTransitionsBuilder(),
          TargetPlatform.linux: const NoPageTransitionsBuilder(),
        },
      ),
```

The `const` on `PageTransitionsTheme` is dropped because the map is no longer constant.

## Steps

1. Add `NoPageTransitionsBuilder` to `page_transitions.dart`.
2. Edit both `pageTransitionsTheme` blocks in `main.dart` exactly as above.
3. Leave `FadeUpPageTransitionsBuilder` and `SharedAxisHorizontalTransitionsBuilder` untouched.

## Check it

- `dart analyze` exits clean.
- `grep -c "NoPageTransitionsBuilder" lib/main.dart` → 10 (five builders, two themes).
- `grep -c "class NoPageTransitionsBuilder" lib/core/router/page_transitions.dart` → 1.
- Manual on `flutter run -d chrome`: tap from Explore into a site, then into a log; pages swap with no slide. On an Android build, the same tap still lifts and fades.

## Don't touch

- The mobile builders and the custom `SharedAxisHorizontalTransitionsBuilder`.
- `themeAnimationDuration: Duration.zero` and the theme colours.
- No new dependency.

## STOP if

- A theme block no longer matches the quote.
- `kIsWeb` is already imported (keep the existing import; do not duplicate).
- A check fails twice.

## When you're done

Web pages open instantly; phones keep the lift. Click from Explore into a site in Chrome.
