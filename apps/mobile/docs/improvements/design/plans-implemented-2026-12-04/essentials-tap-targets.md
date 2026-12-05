# Fix: Some taps land only on the painted glyph

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: flutter-ui-essentials, "Make the whole GestureDetector area tappable"
- **Needs new dependency**: none

## Why

A `GestureDetector` without `behavior` only takes taps on what its child paints. Three controls have unpainted padding around a small glyph, so tapping next to the icon does nothing — and one of them is only 16 px wide.

## Where

```dart
// lib/features/dive_sites/map_screen.dart:945-955 — current
GestureDetector(
  onTap: () {
    _searchController.clear();
    ...
  },
  child: const Padding(
    padding: EdgeInsets.all(AppSpacing.sm),
    child: Icon(...),
```

```dart
// lib/features/social/chat_screen.dart:615-625 — current
GestureDetector(
  onTap: () {
    Navigator.pop(ctx);
    _toggleReaction(messageId, emoji);
  },
  child: Container(
    width: 48,
    height: 48,
    alignment: Alignment.center,
    child: Text(emoji, style: const TextStyle(fontSize: 26)),
  ),
),
```

The `Container` has no colour, so only the emoji paints; the other ~40 px of the cell do not take the tap.

```dart
// lib/features/social/social_feed_screen.dart:556-562 — current
GestureDetector(
  onTap: () => setState(() {
    _replyToId = null;
    _replyToName = null;
  }),
  child: const Icon(Icons.close, size: 16),
),
```

## The fix

Add `behavior: HitTestBehavior.opaque` to all three. For the close icon, give it a 48 px hit box while keeping the 16 px glyph:

```dart
// social_feed_screen.dart — target
GestureDetector(
  behavior: HitTestBehavior.opaque,
  onTap: () => setState(() {
    _replyToId = null;
    _replyToName = null;
  }),
  child: const SizedBox(
    width: 48,
    height: 48,
    child: Icon(Icons.close, size: 16),
  ),
),
```

```dart
// map_screen.dart and chat_screen.dart — target
GestureDetector(
  behavior: HitTestBehavior.opaque,
  onTap: ...,
  child: ...,
),
```

## Steps

1. Add `behavior: HitTestBehavior.opaque` to the three detectors.
2. Replace the bare `Icon` in the reply banner with the 48×48 `SizedBox` wrapper.
3. Change nothing else.

## Check it

- `dart analyze` exits clean.
- `grep -c "HitTestBehavior.opaque" lib/features/social/chat_screen.dart` → at least 1.
- `grep -c "HitTestBehavior.opaque" lib/features/social/social_feed_screen.dart` → at least 1.
- Manual: on the map, tap the empty 8 px around the clear-search X; the query clears. In chat, tap the corner of a reaction cell away from the emoji; it reacts. In the reply banner, tap just outside the 16 px X; it cancels.

## Don't touch

- `GestureDetector`s whose child fully paints (images, decorated containers, `OceanCard`).
- `InkWell`/`ListTile` tap targets.

## STOP if

- One of the three already has a `behavior`.
- The close icon is inside a button that already defines its own hit area.

## When you're done

The clear-search X, chat reactions and the reply-banner close all take a tap on their whole box, not only on the glyph. Try tapping just beside each one.