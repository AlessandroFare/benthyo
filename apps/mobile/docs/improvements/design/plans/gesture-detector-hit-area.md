# Fix: Taps land only on the painted part of a chip

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/gesture-detector-hit-area
- **Needs new dependency**: none

## Why

by default `GestureDetector` only takes taps on what its child paints, so the padding and the gaps between an icon and a text do nothing. The user taps the row and misses. The whole box should take the tap.

## Where

```dart
// lib/features/profile/public_profile_screen.dart:379-393 — current
            child: GestureDetector(
              onTap: () {
                AppSound.play(SoundMoment.toggle);
                widget.onSelected(i);
              },
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                decoration: BoxDecoration(
                  color: active ? scheme.primary : Colors.transparent,
```

```dart
// lib/features/trips/trip_detail_screen.dart:342-354 — current
                  child: GestureDetector(
                    onTap: () {
                      AppSound.play(SoundMoment.toggle);
                      onSelected(i);
                    },
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color:
                            i == selected ? scheme.primary : Colors.transparent,
```

An unselected chip paints only its border (profile) or nothing but the glyphs (trip days), so taps in the padding miss.

## The fix

Add one line to each detector:

```dart
behavior: HitTestBehavior.opaque,
```

## Steps

1. Add `behavior: HitTestBehavior.opaque,` to both `GestureDetector`s.
2. Change nothing else.

## Check it

- `dart analyze` shows no new issues above baseline.
- `grep -c "HitTestBehavior.opaque" lib/features/profile/public_profile_screen.dart` → at least 1.
- `grep -c "HitTestBehavior.opaque" lib/features/trips/trip_detail_screen.dart` → at least 1.
- Manual: on an unselected profile tab and an unselected trip day, tap the empty padding beside the label; the tab/day selects.

## Don't touch

- Detectors whose child fully paints (photos, decorated containers, ocean cards).
- `translucent` cases where a widget behind should also receive the tap.

## STOP if

- Either detector already has a `behavior`.
- A check fails twice.

## When you're done

Chips take the tap anywhere in their box. Tap beside a profile tab label to feel it.
