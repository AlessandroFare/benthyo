import 'package:flutter/material.dart';

import 'contour_painter.dart';

/// Stand-in art for a marine species with no photograph yet: the brand's
/// sounding rings, not a generic paw or a broken-image glyph. The app ships
/// no stock imagery, so this is what every thumb falls back to.
class SpeciesThumb extends StatelessWidget {
  const SpeciesThumb({
    super.key,
    required this.width,
    required this.height,
    this.variant = 0,
    this.color,
    this.radius = 0,
  });

  final double width;
  final double height;

  /// Shifts the ring wobble so a list of thumbs is not 12 identical marks.
  final int variant;
  final Color? color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color ?? scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          painter: ContourPainter(
            contour: scheme.onSurfaceVariant.withValues(alpha: 0.55),
            variant: variant,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}
