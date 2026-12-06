import 'package:material_ui/material_ui.dart';

/// The Benthyo mark: three stroked waves with the coral dot, drawn so the
/// splash and the boot screen show the logo, not a letter.
///
/// The same shape is `apps/landing/assets/logo.svg`; keeping it as a painter
/// avoids shipping a raster at one size and stays crisp on every display.
class BenthyoMark extends StatelessWidget {
  const BenthyoMark({
    super.key,
    required this.size,
    required this.color,
    required this.accent,
  });

  final double size;

  /// The wave strokes.
  final Color color;

  /// The dot on the middle wave.
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _MarkPainter(color: color, accent: accent),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter({required this.color, required this.accent});

  final Color color;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    // The mark is authored on a 48x48 grid, exactly like the SVG viewBox.
    canvas.save();
    canvas.scale(size.width / 48);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;

    Path wave(double y) => Path()
      ..moveTo(5, y)
      ..cubicTo(14, y, 17, y + 5, 24, y + 5)
      ..cubicTo(31, y + 5, 34, y, 43, y);

    for (final y in const [16.0, 26.0, 36.0]) {
      canvas.drawPath(wave(y), stroke);
    }
    canvas.drawCircle(const Offset(24, 31), 4.4, Paint()..color = accent);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.accent != accent;
}
