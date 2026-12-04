import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/num_x.dart';

/// A number that counts up to its value once, when it first appears.
///
/// A stat that pops in reads as a page refresh; one that arrives reads as a
/// gauge. The count is skipped when the system asks for less motion, and the
/// final value is what a screen reader announces.
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    this.suffix = '',
    this.style,
    this.duration = const Duration(milliseconds: 650),
  });

  final int value;
  final String suffix;
  final TextStyle? style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final text = '${value.humanizedCount()}$suffix';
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
          '${current.humanizedCount()}$suffix',
          style: tabularStyle,
          maxLines: 1,
        ),
      ),
    );
  }
}
