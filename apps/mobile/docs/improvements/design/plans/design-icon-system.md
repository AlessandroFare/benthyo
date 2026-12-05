# Fix: Two icon hands on primary surfaces

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: `app-designer` audit — icon consistency (style itself unchanged)
- **Needs new dependency**: none

## Why

The app owns a drawn glyph set (`BenthyoGlyph`: compass, logbook, tank, turtle…) used on the bar, markers and log answers — and still reaches for stock Material icons 420 times in features. On one screen a custom turtle sits next to a stock `place` pin and the hand changes mid-glance.

## Where

```dart
// lib/core/icons/benthyo_icons.dart — the set's own contract
/// Benthyo's own icon set: charts, water and dive gear drawn on one 24-unit
/// grid with one stroke weight and round caps, so a tab and a log answer
/// read as the same hand.
```

```dart
// lib/features/dive_sites/widgets/marker_cluster_layer.dart — siteTypeIcon
    SiteType.reef => Icons.grass,
    SiteType.wreck => Icons.anchor,
    SiteType.wall => Icons.format_align_right,
    SiteType.cave => Icons.circle_outlined,
```

## The fix

Extend the glyph set only where a primary surface needs it, then swap:

1. Add glyphs for the missing primary concepts, same 24-unit grid/stroke/caps: `pin` (site), `wall`, `cave`, centred tile `gear` if absent. Follow the file's existing drawing style; one size, no fills beyond existing practice.
2. Swap `siteTypeIcon` to the glyphs.
3. Swap the remaining primary-surface Material icons (empty states' heroes, contact rows, map status chips, list leading icons) where a glyph exists or was just added.
4. Keep Material icons for system chrome only: back, close, check, search, chevrons, visibility, delete — readers expect those hands.

## Steps

1. Inventory `Icons.` uses in `lib/features` grouped by surface (map, lists, forms, settings).
2. Add missing glyphs.
3. Swap per surface, analyze + test each.

## Check it

- `dart analyze` shows no new issues above baseline.
- `grep -c "Icons.anchor" lib/features/dive_sites/widgets/marker_cluster_layer.dart` → 0.
- Manual: map pins, an empty state and a contact row all read in the same stroke weight; chrome icons unchanged.

## Don't touch

- The glyph drawings' style/grid, the nav glyphs (already correct).
- System chrome icons listed above.
- No new dependency, no icon font.

## STOP if

- A concept cannot be drawn in the set's style without becoming a different metaphor (report; keep the Material icon).
- A glyph renders illegibly at 20–24 px (report the concept, keep the stock icon).
- A check fails twice.

## When you're done

Primary surfaces speak with one drawn hand; system chrome keeps its familiar one. Open the map and an empty list side by side.
