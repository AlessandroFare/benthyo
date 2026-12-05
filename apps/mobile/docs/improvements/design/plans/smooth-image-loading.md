# Fix: A few photos still show a spinner instead of a flat tile

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/smooth-image-loading
- **Needs new dependency**: none

## Why

images in Flutter load with no transition, no placeholder and no failure state. They just pop in. Make it calmer: Show a plain grey box until each picture is ready and fade it in. If fails show a subtle broken image icon, never a technical message. The article also says to keep placeholders simple and avoid loading indicators.

## Where

```dart
// lib/features/species/species_detail_screen.dart:75-82 — current
                      child: CachedNetworkImage(
                          imageUrl: species.imageUrl!,
                          height: 220,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: scheme.surfaceContainerHighest,
                            child: const Center(
```

The placeholder continues with a `CircularProgressIndicator`. Same pattern in `lib/features/profile/badge_detail_screen.dart` (placeholder around its `CachedNetworkImage`).

Everything else already holds a flat tile: verify with the grep in "Check it" and leave those alone.

## The fix

```dart
// placeholder target in both files
placeholder: (context, url) => Container(
  color: scheme.surfaceContainerHighest,
),
```

Keep each file's existing `errorWidget` exactly as-is.

## Steps

1. Replace the two spinner placeholders with the flat container above.
2. Remove the now-unused child widgets only inside those placeholders.

## Check it

- `dart analyze` shows no new issues above baseline.
- `grep -c "CircularProgressIndicator" lib/features/species/species_detail_screen.dart` → 0.
- `grep -c "CircularProgressIndicator" lib/features/profile/badge_detail_screen.dart` → 0.
- Manual on a throttled connection: the hero and badge hold a flat tile, then the photo fades in; no spinner.

## Don't touch

- `AppNetworkImage` and its fade; list skeletons (`ShimmerSkeleton`) which are page loading, not image placeholders.
- Any `errorWidget`.

## STOP if

- A placeholder no longer contains a spinner.
- A check fails twice.

## When you're done

Two large photos stop showing a spinner while they load. Open a species page on a slow connection.
