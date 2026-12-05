# Fix: The brand logo appears a frame late

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/precache-icons
- **Needs new dependency**: none

## Why

The only in-app bitmap is the brand mark in the app bar and on the login screen. Flutter decodes it when the first widget asks, so it lands one or two frames after the page and visibly pops in. Preloading it as soon as the first frame exists removes that flash.

## Where

The asset is declared and drawn in two places:

```dart
// lib/core/widgets/app_scaffold.dart:68 — current
                        child: Image.asset(
                          'assets/brand/icon-1024.png',
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                        ),
```

```dart
// lib/features/auth/login_screen.dart:143 — current
              child: Image.asset(
                'assets/brand/icon-1024.png',
                width: 88,
                height: 88,
                fit: BoxFit.cover,
              ),
```

Nothing calls `precacheImage` anywhere (`grep -r "precacheImage" lib` finds nothing). The other brand PNGs (`adaptive-background.png`, `adaptive-foreground.png`) are launcher icons and are never drawn by a widget.

## The fix

New file `lib/core/assets/asset_prewarm.dart`:

```dart
import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Bitmaps the first screen can draw. Keep this list tiny: it is decoded
/// before the user needs it, not a general asset loader.
const kPrecachedAssets = <String>[
  'assets/brand/icon-1024.png',
];

/// Starts decoding [kPrecachedAssets] as soon as a MediaQuery exists, then
/// gets out of the way. The widget tree is unchanged.
class AssetPrewarm extends StatefulWidget {
  const AssetPrewarm({super.key, required this.child});

  final Widget child;

  @override
  State<AssetPrewarm> createState() => _AssetPrewarmState();
}

class _AssetPrewarmState extends State<AssetPrewarm> {
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    for (final path in kPrecachedAssets) {
      // Fire-and-forget: the first paint must not wait for the logo.
      unawaited(precacheImage(AssetImage(path), context));
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
```

Then wrap the builder child in `lib/main.dart:105-108`:

```dart
// lib/main.dart — target
      builder: (context, child) => AssetPrewarm(
        child: TapSoundRegion(child: child ?? const SizedBox.shrink()),
      ),
```

If another wrapper already sits there (a changelog gate, for example), put `AssetPrewarm` directly around `TapSoundRegion` and leave the other wrapper outside.

## Steps

1. Create `lib/core/assets/asset_prewarm.dart` exactly as above.
2. In `lib/main.dart`, import `core/assets/asset_prewarm.dart` and wrap the builder's child as shown.

## Check it

- `dart analyze` exits clean.
- `grep -c "AssetPrewarm" lib/main.dart` → 1.
- `grep -c "precacheImage" lib/core/assets/asset_prewarm.dart` → 1.
- Manual: cold-start the app and open the sign-in screen; the 88 px mark is there on the first painted frame, with no blank gap or visible decode.

## Don't touch

- The `Image.asset` calls themselves: they keep working and now hit the cache.
- Sound `.m4a` files (`AppSound` loads them lazily by design; preloading audio would undo that).
- No new dependency.

## STOP if

- Either `Image.asset` path no longer matches `assets/brand/icon-1024.png`.
- `lib/main.dart`'s builder no longer matches the quoted shape.
- A check fails twice.

## When you're done

The brand mark is ready on the first painted frame. Cold-start the app and open Sign in.
