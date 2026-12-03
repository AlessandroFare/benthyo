import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Chart linework: a sounding over nested depth contours. No stock art,
/// no generated imagery — the brand's own visual language.
///
/// [label] is the depth printed beside the sounding; pass null to draw the
/// contours on their own (site heroes with no photo, for instance).
/// [grid] and [mark] are optional so a tiny thumbnail can draw the rings
/// alone.
class ContourPainter extends CustomPainter {
  const ContourPainter({
    this.grid,
    required this.contour,
    this.mark,
    this.variant = 0,
    this.label,
  });

  final Color? grid;
  final Color contour;
  final Color? mark;
  final int variant;
  final String? label;

  @override
  void paint(Canvas canvas, Size size) {
    final gridColor = grid;
    if (gridColor != null) {
      final gridPaint = Paint()
        ..color = gridColor
        ..strokeWidth = 1;
      const divisions = 4;
      for (var i = 1; i < divisions; i++) {
        final x = size.width * i / divisions;
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
        final y = size.height * i / divisions;
        canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      }
    }

    final contourPaint = Paint()
      ..color = contour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final center = Offset(size.width * 0.52, size.height * 0.54);

    for (var ring = 0; ring < 5; ring++) {
      final rx = size.width * (0.10 + ring * 0.072);
      final ry = size.height * (0.08 + ring * 0.066);
      final path = Path();
      const segments = 10;
      for (var i = 0; i <= segments; i++) {
        final angle = (i / segments) * math.pi * 2 + variant * 0.22;
        final wobble = 1 + 0.05 * math.sin(angle * 3 + ring + variant);
        final point = Offset(
          center.dx + math.cos(angle) * rx * wobble,
          center.dy + math.sin(angle) * ry * wobble,
        );
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      path.close();
      canvas.drawPath(path, contourPaint);
    }

    final markColor = mark;
    if (markColor == null) return;

    final markPaint = Paint()
      ..color = markColor
      ..strokeWidth = 1;
    canvas.drawCircle(center, 3, Paint()..color = markColor);
    canvas.drawLine(
      center + const Offset(0, 4),
      center + const Offset(0, 30),
      markPaint,
    );
    canvas.drawLine(
      center + const Offset(-4, 30),
      center + const Offset(4, 30),
      markPaint,
    );

    if (label == null) return;
    final text = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: markColor,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, center + const Offset(8, 22));
  }

  @override
  bool shouldRepaint(covariant ContourPainter oldDelegate) =>
      oldDelegate.variant != variant ||
      oldDelegate.grid != grid ||
      oldDelegate.contour != contour ||
      oldDelegate.mark != mark ||
      oldDelegate.label != label;
}
