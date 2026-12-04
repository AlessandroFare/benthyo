# Fix: The review sheet opens and closes mechanically

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/smooth-draggable-bottom-sheets
- **Needs new dependency**: none

## Why

Material's `showModalBottomSheet` opens and closes on a fixed curve, and a drag only decides whether to dismiss; it never follows the finger. The review sheet is a small, non-scrolling modal, exactly the case the article's spring route is built for: it moves with the drag and carries the release velocity into the close.

## Where

```dart
// lib/features/discovery/widgets/site_review_sheet.dart:62-78 — current
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: scheme.surfaceContainerHighest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.lg),
      ),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.md,
        top: AppSpacing.sm,
        bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
      ),
      child: StatefulBuilder(
```

The sheet body is a `Column(mainAxisSize: MainAxisSize.min)` with two fields and a button: it does not scroll, which is the article's requirement.

Other sheets are out of scope: `showOptionSheet` (`lib/core/widgets/wheel_picker_sheet.dart:129`) contains a scrollable list, and the filter/site/species pickers are full-height scrollable sheets.

## The fix

New file `lib/core/widgets/spring_sheet.dart` (the article's route, adapted to this app's surface):

```dart
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A spring-driven replacement for showModalBottomSheet for small,
/// non-scrolling sheets. Dragging follows the finger; the release velocity
/// carries into the open or close spring.
Future<T?> showSpringBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return Navigator.of(context).push(
    SpringSheetRoute<T>(builder: builder),
  );
}

class SpringSheetRoute<T> extends PopupRoute<T> {
  SpringSheetRoute({required this.builder, super.settings});

  final WidgetBuilder builder;

  static const SpringDescription _enterSpring = SpringDescription(
    mass: 1,
    stiffness: 438.6,
    damping: 41.9,
  );
  static const SpringDescription _exitSpring = SpringDescription(
    mass: 1,
    stiffness: 987.0,
    damping: 62.8,
  );

  static const double _overdragResistance = 100;
  static const double _closeVelocity = 0.9;
  static const double _closePosition = 0.5;

  double? _releaseVelocity;
  bool _popped = false;

  @override
  Color? get barrierColor => const Color(0x8A000000);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 300);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 200);

  @override
  Animation<double>? get animation {
    final raw = super.animation;
    if (raw == null) return null;
    return _ClampedAnimation(raw);
  }

  @override
  AnimationController createAnimationController() {
    return AnimationController.unbounded(
      duration: transitionDuration,
      reverseDuration: reverseTransitionDuration,
      vsync: navigator!,
    );
  }

  @override
  Simulation? createSimulation({required bool forward}) {
    final velocity = _releaseVelocity ?? 0;
    _releaseVelocity = null;
    return SpringSimulation(
      forward ? _enterSpring : _exitSpring,
      controller?.value ?? 0,
      forward ? 1 : 0,
      -velocity,
      snapToEnd: true,
    );
  }

  @override
  bool didPop(T? result) {
    _popped = true;
    return super.didPop(result);
  }

  void _dragBy(double relativeDelta) {
    if (_popped) return;
    final controller = this.controller!;
    double delta = relativeDelta;
    if (controller.value > 1) {
      final overshoot = controller.value - 1;
      delta *= 1 / (1 + overshoot * _overdragResistance);
    }
    controller.value -= delta;
  }

  void _endDrag(double relativeVelocity) {
    if (_popped) return;
    final controller = this.controller!;
    final value = controller.value;

    if (value > 1) {
      final overshoot = value - 1;
      final damped =
          relativeVelocity / (1 + overshoot * _overdragResistance);
      controller.animateWith(
        SpringSimulation(_enterSpring, value, 1, -damped, snapToEnd: true),
      );
      return;
    }

    final close = switch (relativeVelocity) {
      > _closeVelocity => true,
      < -_closeVelocity => false,
      _ => value < _closePosition,
    };

    if (close) {
      _releaseVelocity = relativeVelocity;
      navigator?.pop();
    } else {
      controller.animateWith(
        SpringSimulation(
          _enterSpring,
          value,
          1,
          -relativeVelocity,
          snapToEnd: true,
        ),
      );
    }
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: AnimatedBuilder(
        animation: controller!,
        builder: (context, child) {
          return FractionalTranslation(
            translation: Offset(0, 1 - controller!.value),
            child: child,
          );
        },
        child: Builder(
          builder: (context) {
            double height() => context.size?.height ?? 1;
            return GestureDetector(
              excludeFromSemantics: true,
              onVerticalDragUpdate: (details) {
                _dragBy(details.primaryDelta! / height());
              },
              onVerticalDragEnd: (details) {
                _endDrag(details.velocity.pixelsPerSecond.dy / height());
              },
              onVerticalDragCancel: () => _endDrag(0),
              child: SizedBox(
                width: double.infinity,
                child: SheetContainer(child: builder(context)),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The surface for [showSpringBottomSheet]: the app's sheet colour with the
/// same top radius the Material sheet had.
class SheetContainer extends StatelessWidget {
  const SheetContainer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      type: MaterialType.transparency,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.lg),
        ),
        child: ColoredBox(
          color: scheme.surfaceContainerHighest,
          child: child,
        ),
      ),
    );
  }
}

class _ClampedAnimation extends Animation<double>
    with AnimationWithParentMixin<double> {
  _ClampedAnimation(this.parent);

  @override
  final Animation<double> parent;

  @override
  double get value => parent.value.clamp(0.0, 1.0);
}
```

Then replace the call in `site_review_sheet.dart`. The builder body stays exactly as it is; only the surface arguments disappear because `SheetContainer` provides them:

```dart
// site_review_sheet.dart — target
  await showSpringBottomSheet<void>(
    context: context,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.md,
        right: AppSpacing.md,
        top: AppSpacing.sm,
        bottom: MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
      ),
      child: StatefulBuilder(
        // ...unchanged...
```

Add the import `../../../core/widgets/spring_sheet.dart`.

## Steps

1. Create `lib/core/widgets/spring_sheet.dart` exactly as above.
2. In `site_review_sheet.dart`, replace `showModalBottomSheet<void>(` with `showSpringBottomSheet<void>(`, delete the `isScrollControlled`, `showDragHandle`, `backgroundColor` and `shape` arguments, and keep the `builder` and everything inside it untouched.
3. Add the import.

## Check it

- `dart analyze` exits clean.
- `grep -c "showSpringBottomSheet" lib/features/discovery/widgets/site_review_sheet.dart` → 1.
- `grep -c "showModalBottomSheet" lib/features/discovery/widgets/site_review_sheet.dart` → 0.
- `grep -c "class SpringSheetRoute" lib/core/widgets/spring_sheet.dart` → 1.
- Manual: open "Review this site"; drag it down slowly and release halfway: it follows the finger and closes with a spring. Drag it up past the top: it resists and settles back. Pull down a little and release slowly: it springs back open.

## Don't touch

- `showOptionSheet` and every scrollable sheet (site/species/operator pickers, filters, layers): a scrollable steals the drag, as the article warns.
- The sheet's content, fields and submit logic.
- No new dependency.

## STOP if

- The review sheet body becomes scrollable.
- Another screen already imports a `SheetContainer` with a different implementation.
- A check fails twice.

## When you're done

The review sheet follows the finger and springs open or closed. Open "Review this site" and drag it.
