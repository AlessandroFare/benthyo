# Fix: Horizontal strips don't look scrollable

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/shader-mask
- **Needs new dependency**: none

## Why

Carousels of photos, species and filter chips sit edge to edge; when the last item happens to end inside the viewport there is no hint that more waits to the right. A soft alpha fade at the two ends tells the diver the strip moves.

## Where

`lib/features/dive_sites/map_screen.dart:1013-1020` already wraps its strip in a `ShaderMask`; leave it alone.

These horizontal lists have no fade. Each is the `child` of a fixed-height `SizedBox`:

- `lib/features/dive_sites/widgets/map_filter_sheet.dart:444-446` — `SizedBox(height: 44, child: ListView.separated(` (country chips)
- `lib/features/profile/profile_screen.dart:177-179` — `SizedBox(height: 112, child: ListView.separated(` (recent dives)
- `lib/features/profile/public_profile_screen.dart:318-320` — `SizedBox(height: 38, child: ListView.separated(` (profile tabs)
- `lib/features/sightings/add_sighting_screen.dart:420-422` — `SizedBox(height: 96, child: ListView.separated(` (photo picker strip)
- `lib/features/sightings/widgets/sighting_photo_gallery.dart:85-87` — `SizedBox(height: 110, child: ListView.separated(`
- `lib/features/sightings/widgets/sighting_photo_gallery.dart:121-123` — `SizedBox(height: 110, child: ListView.separated(`
- `lib/features/sightings/widgets/sighting_photo_gallery.dart:308-310` — `SizedBox(height: 110, child: ListView.separated(`
- `lib/features/species/similar_species_carousel.dart:153-155` — `SizedBox(height: 156, child: ListView.separated(`

## The fix

New file `lib/core/widgets/edge_fade.dart`, the article's reusable mask adapted to one axis:

```dart
import 'package:material_ui/material_ui.dart';

/// Fades both ends of a scrollable so the strip reads as scrollable.
/// Alpha-only mask: identical in light and dark themes.
class EdgeFade extends StatelessWidget {
  const EdgeFade({
    super.key,
    required this.child,
    this.axis = Axis.horizontal,
    this.fadeStart = true,
    this.fadeEnd = true,
  });

  final Widget child;
  final Axis axis;
  final bool fadeStart;
  final bool fadeEnd;

  @override
  Widget build(BuildContext context) {
    final isVertical = axis == Axis.vertical;
    return ShaderMask(
      shaderCallback: (Rect bounds) {
        return LinearGradient(
          begin: isVertical ? Alignment.topCenter : Alignment.centerLeft,
          end: isVertical ? Alignment.bottomCenter : Alignment.centerRight,
          colors: <Color>[
            fadeStart ? const Color(0x00FFFFFF) : const Color(0xFFFFFFFF),
            const Color(0xFFFFFFFF),
            const Color(0xFFFFFFFF),
            fadeEnd ? const Color(0x00FFFFFF) : const Color(0xFFFFFFFF),
          ],
          stops: const <double>[0.0, 0.12, 0.88, 1.0],
        ).createShader(bounds);
      },
      blendMode: BlendMode.dstIn,
      child: child,
    );
  }
}
```

At every location, wrap the `ListView` in place; the `SizedBox` stays outside, so the height is unchanged:

```dart
// target, same shape at every location
SizedBox(
  height: 110,
  child: EdgeFade(
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      // ...unchanged...
    ),
  ),
)
```

## Steps

1. Create `lib/core/widgets/edge_fade.dart` exactly as above.
2. In each of the 8 files under "Where", import `../../core/widgets/edge_fade.dart` (adjust the `../` depth: `../../../core/...` for the widgets folders).
3. At each location, add `EdgeFade(` around the existing `ListView` and close it before the `SizedBox`'s closing `)`. Change nothing inside the list.
4. Do not touch `map_screen.dart`.

## Check it

- `dart analyze` exits clean.
- `grep -c "EdgeFade(" lib/features/profile/profile_screen.dart` → 1.
- `grep -c "EdgeFade(" lib/features/sightings/widgets/sighting_photo_gallery.dart` → 3.
- `grep -c "EdgeFade(" lib/features/species/similar_species_carousel.dart` → 1.
- Manual: open a dive log with several photos, scroll the strip to its end; the last photo fades at the right edge and the first fades at the left.

## Don't touch

- `lib/features/dive_sites/map_screen.dart:1013-1020` already has a `ShaderMask`; wrapping again would double the fade.
- Any vertical list (this plan is the horizontal strips only).
- No new dependency.

## STOP if

- A location no longer matches the quoted `SizedBox`/`ListView` pair.
- A list is no longer horizontal.
- A check fails twice.

## When you're done

Photo and species strips fade at both edges. Open a dive log with several photos and scroll the strip sideways.
