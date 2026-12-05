# Fix: Material ripples clash with the chart language

> **Decision (2026-12-04): not implemented, by the owner's call.** The app's
> 8% ink splash is part of its press language; it stays. Close this finding as
> "kept on purpose" and do not execute the plan below.

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/strip-material-tap-effects
- **Needs new dependency**: none

## Why

Benthyo has its own press language: ink cards that lift, a chart with stamped controls, a glass bar. Material buttons, chips, switches and list tiles still answer a tap with a grey ripple or overlay from their component themes, which reads as a second, unintended interaction style.

## Where

```dart
// lib/core/theme/app_theme.dart:615-620 — current
      splashColor: ink.withValues(alpha: 0.08),
      highlightColor: ink.withValues(alpha: 0.05),
      disabledColor: ink3.withValues(alpha: 0.5),
      hintColor: ink3,
      unselectedWidgetColor: ink2,
      tabBarTheme: TabBarThemeData(indicatorColor: controlColor),
```

```dart
// lib/core/theme/app_theme.dart:382-428 — current
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
...
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
...
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
...
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
```

```dart
// lib/core/theme/app_theme.dart:454-466 — current
      navigationBarTheme: NavigationBarThemeData(
        height: 74,
        backgroundColor: raised,
        indicatorColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
```

```dart
// lib/core/theme/app_theme.dart:565-606 — current
      sliderTheme: SliderThemeData(
        ...
        overlayColor: water,
...
      switchTheme: SwitchThemeData(
...
      checkboxTheme: CheckboxThemeData(
...
      radioTheme: RadioThemeData(
        ...
        overlayColor: WidgetStatePropertyAll(water),
      ),
```

## The fix

At the top of `_build` (next to `controlColor`), declare one shared style:

```dart
// Every Material control answers with the app's own press feedback instead.
final noSplash = ButtonStyle(
  overlayColor: const WidgetStatePropertyAll(Colors.transparent),
  splashFactory: NoSplash.splashFactory,
  hoverColor: const WidgetStatePropertyAll(Colors.transparent),
  focusColor: const WidgetStatePropertyAll(Colors.transparent),
  highlightColor: const WidgetStatePropertyAll(Colors.transparent),
);
```

Global switches:

```dart
// lib/core/theme/app_theme.dart — target
      splashColor: Colors.transparent,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
```

Component themes that already set a style get `.merge(noSplash)`:

```dart
style: FilledButton.styleFrom(...).merge(noSplash),
style: OutlinedButton.styleFrom(...).merge(noSplash),
style: TextButton.styleFrom(...).merge(noSplash),
style: IconButton.styleFrom(...).merge(noSplash),
```

Add the overlay to the bar and tabs:

```dart
navigationBarTheme: NavigationBarThemeData(
  height: 74,
  backgroundColor: raised,
  indicatorColor: Colors.transparent,
  surfaceTintColor: Colors.transparent,
  overlayColor: const WidgetStatePropertyAll(Colors.transparent),
  ...
),

tabBarTheme: TabBarThemeData(
  indicatorColor: controlColor,
  overlayColor: const WidgetStatePropertyAll(Colors.transparent),
  splashFactory: NoSplash.splashFactory,
),
```

Controls:

```dart
sliderTheme: SliderThemeData(
  ...
  overlayColor: Colors.transparent,
  overlayShape: SliderComponentShape.noOverlay,
),

switchTheme: SwitchThemeData(
  ...,
  overlayColor: const WidgetStatePropertyAll(Colors.transparent),
),

checkboxTheme: CheckboxThemeData(
  ...,
  overlayColor: const WidgetStatePropertyAll(Colors.transparent),
  splashRadius: 0,
),

radioTheme: RadioThemeData(
  ...,
  overlayColor: const WidgetStatePropertyAll(Colors.transparent),
  splashRadius: 0,
),
```

If the app uses `SegmentedButton` (Sea life's switcher), add:

```dart
segmentedButtonTheme: SegmentedButtonThemeData(style: noSplash),
```

## Steps

1. Add the `noSplash` style in `_build`.
2. Replace the global splash/highlight lines with the five transparent values plus `splashFactory`.
3. Merge `noSplash` into the four button themes (`filled`, `outlined`, `text`, `icon`).
4. Add `overlayColor` to `navigationBarTheme` and `tabBarTheme`.
5. Replace the slider/switch/checkbox/radio overlay values as shown, and add `segmentedButtonTheme` if `SegmentedButton` is used.
6. Leave every size, colour, shape and shadow as it is.

## Check it

- `dart analyze` exits clean.
- `grep -c "NoSplash" lib/core/theme/app_theme.dart` → 3 (global, tab bar, segmented button).
- `grep -c "splashColor: Colors.transparent" lib/core/theme/app_theme.dart` → 1.
- `grep -c "overlayColor: const WidgetStatePropertyAll(Colors.transparent)" lib/core/theme/app_theme.dart` → at least 4.
- Manual: tap a filled "Apply" button, a chip, a switch and a list tile; the press reads through the app's own state change, with no grey circle spreading from the finger. Check light and dark themes.

## Don't touch

- `OceanCard`/`SoundToggleRegion`/`InkWell` that already run their own press animation.
- `textSelectionTheme` (selection colour is not a tap effect).
- The glass nav's own material; only the Material overlay is removed.
- No new dependency.

## STOP if

- A component theme in "Where" no longer matches (merge into the current one instead of replacing it).
- Removing the ripple leaves a control with no pressed state at all (report the control; its own style needs a pressed colour).
- A check fails twice.

## When you're done

Buttons and chips answer with the app's own press state, without a grey ripple.
