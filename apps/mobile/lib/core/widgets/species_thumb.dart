import 'package:material_ui/material_ui.dart';

/// Stand-in art for a marine species with no photograph yet. A deep-water
/// gradient with a bubble mark reads as a deliberate "no photo yet" tile; the
/// old contour lines looked like a chart fragment and were mistaken for a
/// broken image.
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

  /// Shifts the gradient and bubbles so a list of thumbs is not identical.
  final int variant;
  final Color? color;
  final double radius;

  static const _gradients = [
    [Color(0xFF0B2A3A), Color(0xFF12556B)],
    [Color(0xFF10333F), Color(0xFF1C6B6E)],
    [Color(0xFF0A2436), Color(0xFF175A7A)],
  ];

  @override
  Widget build(BuildContext context) {
    final colors = _gradients[variant % _gradients.length];
    final iconSize = (width < height ? width : height) * 0.42;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: color == null ? colors : [color!, colors.last],
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              left: width * 0.18 + (variant % 5) * 3,
              top: height * 0.22,
              child: _Bubble(size: iconSize * 0.12),
            ),
            Positioned(
              right: width * 0.22,
              top: height * 0.62,
              child: _Bubble(size: iconSize * 0.08),
            ),
            Icon(
              Icons.bubble_chart,
              size: iconSize,
              color: Colors.white.withValues(alpha: 0.28),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
        ),
      ),
    );
  }
}
