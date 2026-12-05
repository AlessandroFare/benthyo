# Fix: A tapped profile tab can stay half off-screen

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/tab-visibility
- **Needs new dependency**: none

## Why

The public profile uses a custom horizontal tab strip. When the strip is wider than the screen and a tab near the end is tapped, the selection changes but the strip does not move, so the active tab can sit half outside the viewport. Material's `TabBar` does this for you; a custom one has to call `Scrollable.ensureVisible`.

## Where

```dart
// lib/features/profile/public_profile_screen.dart:304-318 — current
class _TabStrip extends StatelessWidget {
  const _TabStrip({
    required this.tabs,
    required this.selected,
    required this.onSelected,
  });

  final List<String> tabs;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
```

and the item has no key (`public_profile_screen.dart:320-326`):

```dart
// current
          return SoundToggleRegion(
            child: GestureDetector(
              onTap: () {
                AppSound.play(SoundMoment.toggle);
                onSelected(i);
              },
```

## The fix

Convert `_TabStrip` to a stateful widget that owns one key per tab and scrolls the selected one into view. Keep the exact item look and the sound call.

```dart
class _TabStrip extends StatefulWidget {
  const _TabStrip({
    required this.tabs,
    required this.selected,
    required this.onSelected,
  });

  final List<String> tabs;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  State<_TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<_TabStrip> {
  late final List<GlobalKey> _keys = List.generate(
    widget.tabs.length,
    (_) => GlobalKey(),
  );

  @override
  void initState() {
    super.initState();
    // The strip is not laid out on the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollTo(widget.selected);
    });
  }

  @override
  void didUpdateWidget(_TabStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      _scrollTo(widget.selected);
    }
  }

  void _scrollTo(int index) {
    final context = _keys[index].currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      alignment: 0.5,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: widget.tabs.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, i) {
          final active = i == widget.selected;
          return SoundToggleRegion(
            key: _keys[i],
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
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: active ? scheme.primary : scheme.outline,
                  ),
                ),
                child: Text(
                  widget.tabs[i],
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: active ? scheme.onPrimary : scheme.onSurface,
                      ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
```

## Steps

1. Replace the `_TabStrip` class in `lib/features/profile/public_profile_screen.dart` with the target above.
2. Change nothing in how `_TabStrip` is constructed by the parent.

## Check it

- `dart analyze` exits clean.
- `grep -c "Scrollable.ensureVisible" lib/features/profile/public_profile_screen.dart` → 1.
- `grep -c "class _TabStripState" lib/features/profile/public_profile_screen.dart` → 1.
- Manual: open a public profile with six follow lists on a narrow phone, tap the last tab; the strip scrolls so the selected tab is centred and fully visible.

## Don't touch

- The map filter country chips (`map_filter_sheet.dart`): they are filters in a sheet, selection happens on the chip the finger already sees.
- The Material `TabBar` in `dive_site_detail_screen.dart`: it handles visibility itself.
- `SoundToggleRegion` and `AppSound`.

## STOP if

- `_TabStrip` no longer matches the quote.
- The widget is already stateful (then add only the keys and `_scrollTo`).
- A check fails twice.

## When you're done

The selected profile tab centres itself. Tap the last tab on a narrow phone.
