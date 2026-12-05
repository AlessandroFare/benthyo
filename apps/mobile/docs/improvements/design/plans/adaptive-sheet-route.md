# Fix: Full-height pickers slide up like a file drawer

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/adaptive-sheet-route
- **Needs new dependency**: none — deliberate deviation, see below

## Why

full-screen modals that open from the bottom either use the iOS 13 sheet style, which looks dated now, or just slide up mechanically. Make them modern and smooth, closing with a pull down from the top.

## Where

```dart
// lib/features/dive_sites/widgets/site_picker_sheet.dart:17-20 — current shape
    return showModalBottomSheet<DiveSite>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
```

Full-height `isScrollControlled: true` pickers: `site_picker_sheet.dart:19`, `species_picker_sheet.dart:16`, `operator_picker_sheet.dart:17`, `diver_search_sheet.dart:20`, `send_dive_sheet.dart:25`, `life_list_filter_sheet.dart:165`, `map_layer_sheet.dart:72`, plus `wheel_picker_sheet.dart:22,142` (option/wheel sheets).

The exemplar already in the app: `map_filter_sheet.dart:32` and its `DraggableScrollableSheet(initialChildSize: 0.85, minChildSize: 0.5, maxChildSize: 0.95)`.

## The fix (deviation from the article, recorded)

The article proposes the `stupid_simple_sheet` package for an iOS-26 look. This app's direction (see `DIRECTION.md`) is the nautical chart in both themes; importing an iOS-glass package would fight it and add a dependency against the zero-dependency rule. The article's *goal* — a modern, rounded, pull-to-close sheet — is reached with widgets the app already has:

1. Wrap each picker's body in `DraggableScrollableSheet` like the filter sheet (`initialChildSize: 0.9`, `minChildSize: 0.5`, `maxChildSize: 1.0`), inside the existing `showModalBottomSheet(isScrollControlled: true)`.
2. Give the sheet the app's standard surface: `backgroundColor: scheme.surfaceContainerHighest`, `shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)))`, `showDragHandle: true` where missing.
3. Pass the sheet's `scrollController` to its inner list so drag-to-close and list scroll compose.

## Steps

1. For each picker, convert the builder root to the `DraggableScrollableSheet` shape above.
2. Keep every row, search field and callback untouched.
3. One picker per commit-sized change; analyze after each.

## Check it

- `dart analyze` shows no new issues above baseline.
- `grep -c "DraggableScrollableSheet" lib/features/dive_sites/widgets/site_picker_sheet.dart` → 1.
- Manual: open Choose a site; drag it down: it resizes and then closes; scroll the list inside without the sheet stealing the gesture; drag up: it expands full height.

## Don't touch

- Small non-scrolling sheets (see `smooth-draggable-bottom-sheets.md`).
- The filter sheet (already the exemplar).
- No `stupid_simple_sheet` dependency.

## STOP if

- A picker body cannot take a scroll controller (report the list type).
- Dragging closes the sheet while scrolling its list (the controller wiring is wrong; fix wiring, not the design).
- A check fails twice.

## When you're done

Pickers open as modern sheets you pull down to close, consistent with the filter sheet. Open Choose a site and drag it.
