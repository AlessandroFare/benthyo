# Fix: Buttons, rows and chips press three different ways

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: `feel` skill — move 1 (press), from the audit
- **Needs new dependency**: none

## Why

A dive log saves with a sink-and-spring press, a list row answers with a Material ripple, and a custom chip does nothing at all until it navigates. The finger cannot predict the app. The app already owns the right primitive (`PressScale`, `OceanCard`); it is just not the one everywhere.

Tone: crisp (see `DIRECTION.md`). Press = fast sink (150 ms), spring back slower (250 ms), reduced motion dims instead — exactly what `PressScale` does today.

## Where

```dart
// lib/core/widgets/press_scale.dart — the exemplar, already correct
/// Press feedback for the app's own touch surfaces — nav items, answer cards,
/// things that are not a Material button.
```

Counter-examples to migrate (custom tappables with no press feedback):

- `lib/features/dive_sites/widgets/marker_cluster_layer.dart` marker stamps (custom `GestureDetector` bubbles)
- `lib/features/social/social_feed_screen.dart` post cards' custom tap zones
- `lib/features/profile/profile_screen.dart` stat tiles / recent-dive cards
- choice chips in `lib/features/dive_logs/dive_log_create_screen.dart` answer cards (already partly `PressScale` — finish the rest)

Material buttons (`FilledButton`, `IconButton`, `ListTile`) keep their ripple: the owner decided 2026-12-04 that the ink press language stays. This plan touches only custom surfaces.

## The fix

Wrap each custom tappable surface in the existing widget — no new implementation:

```dart
PressScale(
  scale: 0.97, // 0.98 for large cards, 0.94 for small chips, per PressScale docs
  child: <the existing surface>,
)
```

Keep the surface's own `onTap`, sound and haptic calls exactly where they are; `PressScale` only watches the pointer.

## Steps

1. Inventory the four sites above; wrap each custom tappable root.
2. Where a surface already includes `PressScale`, leave it (do not double-wrap).
3. Analyze after each file.

## Check it

- `dart analyze` shows no new issues above baseline.
- `grep -c "PressScale" lib/features/dive_sites/widgets/marker_cluster_layer.dart` → at least 1.
- Manual (device/emulator): press a marker stamp, a post card and a recent-dive card — all sink and spring back the same way; with reduced motion on, they dim instead.

## Don't touch

- Material buttons and their ripple (owner decision, see `DIRECTION.md`).
- `OceanCard` (already correct), the nav bar (already `PressScale`-based).
- Gesture timing of handlers; never delay an action for the animation.

## STOP if

- A surface's tap is handled by an inner `InkWell` that would double-trigger under `PressScale`'s listener (report; `PressScale` is listener-only by design, so this should not happen).
- A check fails twice.

## When you're done

Every custom surface answers a press the same crisp way. Press a map marker and a feed card back to back.
