# Fix: Large system text breaks the layout

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/text-scale-factor
- **Needs new dependency**: none

## Why

At a 1.5× or 1.8× system text size, labels, chart rows and the bottom bar overflow: the app has no ceiling on `textScaler`. The article's rule is to keep the user's preference but cap it at a size the layouts survive, then verify at that size.

## Where

```dart
// lib/main.dart:105-108 — current
      // One place for the tap sound: every button, InkWell and nav item.
      builder: (context, child) =>
          TapSoundRegion(child: child ?? const SizedBox.shrink()),
    );
```

`grep -r "textScaler\|textScaleFactor" lib` finds nothing.

## The fix

Replace the builder expression with one that clamps the inherited scaler:

```dart
// lib/main.dart — target
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(maxScaleFactor: 1.1),
          ),
          child: TapSoundRegion(child: child ?? const SizedBox.shrink()),
        );
      },
    );
```

If another wrapper sits in the builder (a changelog gate, an asset prewarm), keep it inside `TapSoundRegion` or around it; only the `MediaQuery` wrapping is new.

## Steps

1. Replace the builder in `lib/main.dart` with the target above.
2. Change nothing else in the `MaterialApp.router`.

## Check it

- `dart analyze` exits clean.
- `grep -c "maxScaleFactor" lib/main.dart` → 1.
- Manual: set the phone/browser font size to the largest setting, open the map, a dive log detail and Settings; no yellow/black overflow stripes, labels wrap inside their boxes, the bottom bar stays on one line. Then set the smallest size and confirm the app is still readable.

## Don't touch

- The theme's font sizes and `TextStyle`s.
- `MediaQuery` uses inside individual screens.
- No new dependency.

## STOP if

- The builder no longer matches the quote.
- The app already clamps `textScaler` somewhere above the router.
- A check fails twice.

## When you're done

Very large system text no longer breaks the layout. Set the largest font size and open Settings and a dive site.
