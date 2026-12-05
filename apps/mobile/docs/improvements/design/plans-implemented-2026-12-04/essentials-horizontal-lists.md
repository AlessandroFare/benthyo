# Fix: Two horizontal strips are clipped by page padding

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: flutter-ui-essentials, "When a page contains a horizontal list, don't put horizontal padding on the page's scroll view"
- **Needs new dependency**: none

## Why

A horizontal strip inside a page whose scroll view has horizontal padding can only scroll inside that inset viewport: items vanish 16 px before the screen edge instead of sliding past it. The page should be edge to edge and each section should carry its own padding.

## Where

```dart
// lib/features/profile/public_profile_screen.dart:74-75 — current
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
```
with `_TabStrip` at `:229` and the tab content (`_DivesTab`, `_PostsTab`, `_PhotosTab`, `_AboutTab`) as later children.

```dart
// lib/features/species/species_detail_screen.dart:58-63 — current
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.xl,
                  ),
```
with `SimilarSpeciesCarousel` at `:157` as the last child. The carousel already owns `padding: EdgeInsets.symmetric(horizontal: AppSpacing.md)`.

## The fix

1. Remove horizontal padding from the page scroll view.
2. Put it back on every child except the horizontal strip.
3. The strip keeps (or gets) its own `padding: EdgeInsets.symmetric(horizontal: AppSpacing.md)`.

```dart
// public_profile_screen.dart — target
return ListView(
  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
  children: [
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Row(...), // the header
    ),
    const SizedBox(height: AppSpacing.lg),
    _TabStrip( // its ListView gets the padding inside
      tabs: _tabs,
      selected: _index,
      onSelected: (i) => setState(() => _index = i),
    ),
    const SizedBox(height: AppSpacing.md),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: switch (_index) { ... },
    ),
  ],
);
```

```dart
// public_profile_screen.dart, _TabStrip build — target
child: ListView.separated(
  scrollDirection: Axis.horizontal,
  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
  ...
```

```dart
// species_detail_screen.dart — target
child: ListView(
  padding: const EdgeInsets.only(
    top: AppSpacing.md,
    bottom: AppSpacing.xl,
  ),
  children: [
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [ /* image, credit, name, taxonomy, description, forecast */ ],
      ),
    ),
    const SizedBox(height: AppSpacing.md),
    SimilarSpeciesCarousel(speciesId: speciesId), // already padded inside
  ],
);
```

For the species page, the simplest faithful edit is: keep the current children in their order, wrap the whole non-carousel block in one `Padding(horizontal: AppSpacing.md)`, and leave the carousel outside it. Do not change the carousel's inner padding.

## Steps

1. `public_profile_screen.dart`: change the page padding to vertical only; wrap the header and the tab-content switch in horizontal padding; add horizontal padding to `_TabStrip`'s list.
2. `species_detail_screen.dart`: change the page padding to top/bottom only; wrap every child except `SimilarSpeciesCarousel` in one horizontal `Padding`; leave the carousel as the last child.
3. Do not change any card, colour or text.

## Check it

- `dart analyze` exits clean.
- `grep -c "EdgeInsets.symmetric(vertical: AppSpacing.md)" lib/features/profile/public_profile_screen.dart` → 1.
- `grep -c "padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md)" lib/features/profile/public_profile_screen.dart` → at least 2 (page children + tab list).
- `grep -c "SimilarSpeciesCarousel" lib/features/species/species_detail_screen.dart` → 1.
- Manual: open a public profile, drag the tab strip: the last tab slides under the screen edge. Open a species, drag "Similar species": the cards reach the edge.

## Don't touch

- The map filter sheet: covered by `horizontal-list-padding`.
- The photographic strips that already bleed to the edge.
- The content of the tabs.

## STOP if

- Either ListView no longer matches the quote.
- A child other than the strip itself is a horizontal list (report it; it needs its own padding too).

## When you're done

The public-profile tab strip and the species carousel now slide to the screen edge instead of stopping at the page margin. Open either page and drag the strip.