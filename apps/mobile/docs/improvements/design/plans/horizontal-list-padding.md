# Fix: The country chips are clipped by the sheet's padding

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/horizontal-list-padding
- **Needs new dependency**: none

## Why

The map filter sheet puts horizontal padding on its scroll view, so the country chip strip stops 20 px from each edge and can never slide under the sheet's rounded edge. The list should reach the edges and carry its own horizontal padding; the other rows keep theirs.

## Where

```dart
// lib/features/dive_sites/widgets/map_filter_sheet.dart:123-129 — current
            Expanded(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  _SearchField(
```

```dart
// lib/features/dive_sites/widgets/map_filter_sheet.dart:442-448 — current
      data: (list) => SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: list.length,
```

```dart
// lib/features/dive_sites/widgets/map_filter_sheet.dart:303-324 — current
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            ...
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
```

The direct ListView children that rely on its horizontal padding are `_SearchField`, `_SearchFieldResults`, the `MetaData(SwitchListTile)` block, and every `_Section`.

## The fix

1. Remove the horizontal padding from the page scroll view:

```dart
// current → target
padding: const EdgeInsets.symmetric(horizontal: 20),
padding: EdgeInsets.zero,
```

2. Give `_Section` its own horizontal padding, with an opt-out for the horizontal list:

```dart
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.child,
    this.flushChild = false,
  });

  final String title;
  final Widget child;
  final bool flushChild;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              title.toUpperCase(),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: AppColors.chartInk3,
                  ),
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(height: 1, color: AppColors.chartRule),
          ),
          const SizedBox(height: 10),
          if (flushChild)
            child
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: child,
            ),
        ],
      ),
    );
  }
}
```

3. Mark the Country section as flush and give its list its own padding:

```dart
// current
                    _Section(
                      title: 'Country',
                      child: _CountryChips(
// target
                    _Section(
                      title: 'Country',
                      flushChild: true,
                      child: _CountryChips(
```

```dart
// _CountryChips ListView — target
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          scrollDirection: Axis.horizontal,
```

4. Wrap the three non-section children that lost their padding:

```dart
// current: _SearchField(...) as a direct child
// target:
Padding(
  padding: const EdgeInsets.symmetric(horizontal: 20),
  child: _SearchField(...),
),

// current: _SearchFieldResults(...)
// target:
Padding(
  padding: const EdgeInsets.symmetric(horizontal: 20),
  child: _SearchFieldResults(...),
),

// current: MetaData(metaData: ..., child: SwitchListTile.adaptive(...))
// target:
Padding(
  padding: const EdgeInsets.symmetric(horizontal: 20),
  child: MetaData(metaData: ..., child: SwitchListTile.adaptive(...)),
),
```

Leave the `SizedBox(height: 16)` and `SizedBox(height: 96)` spacers as they are.

## Steps

1. Change the page `ListView` padding to `EdgeInsets.zero`.
2. Replace `_Section` with the target class.
3. Set `flushChild: true` on the Country section.
4. Add `padding: const EdgeInsets.symmetric(horizontal: 20)` to the `_CountryChips` list.
5. Wrap the search field, the search results and the verified switch in the 20 px padding.

## Check it

- `dart analyze` exits clean.
- `grep -c "flushChild" lib/features/dive_sites/widgets/map_filter_sheet.dart` → 3 (field, constructor default use, Country call).
- `grep -c "padding: const EdgeInsets.symmetric(horizontal: 20)" lib/features/dive_sites/widgets/map_filter_sheet.dart` → 6 (three wraps, section title, section rule, chips list).
- Manual: open Filters, drag the country strip; the first chip starts 20 px in, the last can slide under the sheet edge. The search field, difficulty chips and verified switch still line up with the section titles.

## Don't touch

- `_ApplyBar`: it is outside the ListView and already padded by the sheet.
- The critter-group chips: a `Wrap`, not a horizontal list.
- Other sheets (site picker, layer sheet): their lists are not nested in a padded page scrollable.
- No new dependency.

## STOP if

- The ListView or `_Section` no longer matches the quote.
- Any child of the ListView other than the ones listed starts a horizontal list (report it).
- A check fails twice.

## When you're done

Country chips slide under the sheet edge instead of clipping. Open Filters and drag the strip.
