# Fix: Counting-up stats and prices jitter

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/tabular-figures
- **Needs new dependency**: none

## Why

The profile totals animate from 0 to their value, and booking prices sit in one column. In Barlow a `1` is narrower than an `8`, so every tick of the counter shifts the digits after it and the price column doesn't line up. Tabular figures make every digit the same width.

## Where

```dart
// lib/core/widgets/count_up.dart:31 and :44-47 — current
    final text = '$value$suffix';
...
        builder: (_, current, __) => Text(
          '$current$suffix',
          style: style,
          maxLines: 1,
        ),
```

```dart
// lib/features/bookings/booking_list_screen.dart:233-239 — current
                      child: Text(
                        priceLabel,
                        style: textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
```

```dart
// lib/features/bookings/booking_list_screen.dart:243-247 — current
                      Text(
                        '·-$seats seats',
                        style: textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
```

## The fix

In `CountUp`, derive one style with tabular figures and use it in both branches:

```dart
// lib/core/widgets/count_up.dart — target
  @override
  Widget build(BuildContext context) {
    final text = '$value$suffix';
    // The number counts up; without equal-width digits it visibly jitters.
    final tabularStyle = (style ?? const TextStyle()).copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    if (reduceMotion) {
      return Text(text, style: tabularStyle, maxLines: 1);
    }

    return Semantics(
      label: text,
      excludeSemantics: true,
      child: TweenAnimationBuilder<int>(
        tween: IntTween(begin: 0, end: value),
        duration: duration,
        curve: AppCurves.emphasized,
        builder: (_, current, __) => Text(
          '$current$suffix',
          style: tabularStyle,
          maxLines: 1,
        ),
      ),
    );
  }
```

`FontFeature` comes from `dart:ui`; it is re-exported by `material_ui` (the file already imports it for `TextStyle`).

In the booking row, add the feature to both numeric labels:

```dart
// priceLabel
style: textTheme.labelMedium?.copyWith(
  color: scheme.onSurfaceVariant,
  fontFeatures: const [FontFeature.tabularFigures()],
),

// seats
style: textTheme.labelMedium?.copyWith(
  color: scheme.onSurfaceVariant,
  fontFeatures: const [FontFeature.tabularFigures()],
),
```

## Steps

1. Edit `lib/core/widgets/count_up.dart` to the target `build` shown above.
2. Add `fontFeatures: const [FontFeature.tabularFigures()],` to the price and seats text styles in `lib/features/bookings/booking_list_screen.dart`.
3. Touch nothing else.

## Check it

- `dart analyze` exits clean.
- `grep -c "tabularFigures" lib/core/widgets/count_up.dart` → 1.
- `grep -c "tabularFigures" lib/features/bookings/booking_list_screen.dart` → 2.
- Manual: open Profile; while the totals count up, the digits stay in place. Open My bookings with two trips at different prices: the price digits align vertically.

## Don't touch

- Numbers inside sentences ("3 dives since service", "Based on 12 community sightings"): tabular digits look too loose in running text, the article says so.
- The map cluster counts and chart labels: they are not in a column and do not animate.
- No new dependency.

## STOP if

- `CountUp` no longer has the quoted `build` body.
- The booking row no longer has both numeric labels.
- A check fails twice.

## When you're done

Profile counters and booking prices stop jittering. Open Profile while the totals count up.
