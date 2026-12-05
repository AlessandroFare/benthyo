# Fix: Small sheets still open mechanically

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/smooth-draggable-bottom-sheets
- **Needs new dependency**: none (`showSpringBottomSheet` already exists)

## Why

Material's `showModalBottomSheet` opens and closes with a mechanical, soulless motion. Bottom sheets should respond to drags smoothly. The spring sheet exists and the review sheet uses it; seven small non-scrolling sheets still use the mechanical one, so the same gesture feels different depending on the screen.

## Where

Small, non-scrolling bodies (the article's scope):

```dart
// lib/core/changelog/changelog_gate.dart:67 — current shape
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
```

```dart
// lib/features/sightings/add_sighting_screen.dart:346-351 — current
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
```

These call sites, verified small/non-scrolling at plan time:

- `lib/core/changelog/changelog_gate.dart:67`
- `lib/features/bookings/trip_album_screen.dart:258` (photo source actions)
- `lib/features/dive_logs/dive_log_create_screen.dart:1117` (guest draft sheet)
- `lib/features/dive_logs/dive_log_detail_screen.dart:460` (actions sheet)
- `lib/features/dive_logs/dive_log_detail_screen.dart:1416` (verification QR sheet)
- `lib/features/sightings/add_sighting_screen.dart:346` (photo source)
- `lib/features/social/chat_screen.dart:605` (reaction picker)
- `lib/features/dive_sites/dive_site_detail_screen.dart` wreck sheet and `lib/features/dive_sites/map_screen.dart` wreck sheet

Out of scope: every sheet whose body scrolls (pickers, filter, layer, compose, comments, marketplace detail).

## The fix

At each site, replace:

```dart
showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true, // where present
  backgroundColor: ...,       // where present
  shape: ...,                 // where present
  builder: ...,
)
```

with:

```dart
showSpringBottomSheet<void>(
  context: context,
  builder: ...,
)
```

and delete `backgroundColor`/`shape` arguments (`SheetContainer` provides them). Keep `SafeArea(top: false)` wrappers inside the builder where they exist. Import `../../core/widgets/spring_sheet.dart` (adjust depth).

## Steps

1. Migrate the nine sites above, one file at a time.
2. After each, run analyze on that file.

## Check it

- `dart analyze` shows no new issues above baseline.
- `grep -c "showSpringBottomSheet" lib/features/social/chat_screen.dart` → 1.
- `grep -c "showModalBottomSheet" lib/features/social/chat_screen.dart` → 0.
- Manual: open the reaction picker and the photo-source sheet; drag halfway down and flick — they follow the finger and spring closed; drag up past the top and they settle back.

## Don't touch

- Pickers and every scrollable sheet (see `adaptive-sheet-route.md`).
- Sheet contents, callbacks and `Navigator.pop` results.
- The spring sheet implementation itself.

## STOP if

- A listed body turns out to scroll (leave it on Material and report).
- A sheet relies on `isScrollControlled` height behaviour the spring route lacks (report; do not force it).
- A check fails twice.

## When you're done

Every small sheet in the app follows the finger the same way. Drag the reaction picker down and let go halfway.
