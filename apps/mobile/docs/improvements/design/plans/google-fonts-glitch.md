# Fix: Text switches font a moment after launch

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/google-fonts-glitch
- **Needs new dependency**: none (`google_fonts` is already in `pubspec.yaml`)

## Why

The theme uses two Google Fonts families and asks for a family name, not a loaded font. On a cold install the tab and headings paint in the platform font and swap to Barlow/Barlow Condensed once the download lands. Preloading the exact weights used removes the swap on the first frame.

## Where

```dart
// lib/core/theme/app_theme.dart:185-187 — current
    final displayFont = GoogleFonts.getFont('Barlow Condensed').fontFamily;
    final bodyFont = GoogleFonts.getFont('Barlow').fontFamily;
```

The weights actually used in the theme are: Barlow Condensed **w600**, Barlow **w400**, **w500**, **w600**, **w700** (read `app_theme.dart:190-300`; there are no italics).

```dart
// lib/main.dart:47-58 — current
Future<void> _boot() async {
  await Future.wait([
    initializeSupabase(),
    DiveMapTileCache.initialize(),
    AppSound.instance.init(),
  ]);
  runApp(_app());
```

Nothing calls `GoogleFonts.pendingFonts` (`grep -r "pendingFonts" lib` finds nothing).

## The fix

New file `lib/core/theme/font_preload.dart`:

```dart
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Every weight the theme uses. `pendingFonts` loads only the weights named
/// here, so each one must match `app_theme.dart` or it swaps in later.
Future<void> preloadBenthyoFonts() async {
  await GoogleFonts.pendingFonts([
    GoogleFonts.barlowCondensed(fontWeight: FontWeight.w600),
    GoogleFonts.barlow(fontWeight: FontWeight.w400),
    GoogleFonts.barlow(fontWeight: FontWeight.w500),
    GoogleFonts.barlow(fontWeight: FontWeight.w600),
    GoogleFonts.barlow(fontWeight: FontWeight.w700),
  ]);
}
```

Add it to the existing parallel boot, so it costs no extra serial time:

```dart
// lib/main.dart — target
Future<void> _boot() async {
  await Future.wait([
    initializeSupabase(),
    DiveMapTileCache.initialize(),
    AppSound.instance.init(),
    preloadBenthyoFonts(),
  ]);
  runApp(_app());
```

and the import `import 'core/theme/font_preload.dart';` near the other core imports.

## Steps

1. Create `lib/core/theme/font_preload.dart` exactly as above.
2. In `lib/main.dart`, import it and add `preloadBenthyoFonts(),` as the fourth entry of the existing `Future.wait`.
3. Do not change `app_theme.dart`.

## Check it

- `dart analyze` exits clean.
- `grep -c "GoogleFonts\\." lib/core/theme/font_preload.dart` → 5.
- `grep -c "preloadBenthyoFonts" lib/main.dart` → 1.
- Manual: clear the browser cache (or reinstall on a phone), open the app: the first painted tab labels and headings are already Barlow, with no visible swap.

## Don't touch

- `app_theme.dart` and its `GoogleFonts.getFont` calls: they keep registering the family; the preload only warms the weights.
- The shader pre-warm and the other boot calls: keep the `Future.wait` order and contents, just add one entry.
- No new dependency, no bundled font assets (out of scope).

## STOP if

- `_boot` no longer contains the quoted `Future.wait`.
- A weight used in `app_theme.dart` is missing from the preload list (re-read the theme; add it rather than guessing).
- `dart analyze` reports an unknown `GoogleFonts.barlowCondensed` (the family name may have changed; report instead of renaming).
- A check fails twice.

## When you're done

Text is already Barlow from frame one. Clear the browser cache and open the app.
