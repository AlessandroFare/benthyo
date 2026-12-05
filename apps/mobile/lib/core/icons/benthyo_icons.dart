import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Benthyo's own icon set: charts, water and dive gear drawn on one 24-unit
/// grid with one stroke weight and round caps, so a tab and a log answer read
/// as the same hand. Material's set has no tank, suit or turtle worth the
/// name, which is why the log form used `waves` six times and `checkroom` six
/// times for answers as different as "strong current" and "drysuit".
///
/// An answer that differs only by a number (nitrox 32/36/40, wetsuit 3/5/7 mm)
/// shares one glyph on purpose: at 25 px a count of ticks is not readable, and
/// the number is already in the label.
enum BenthyoGlyph {
  // Navigation.
  compass,
  logbook,
  fish,
  shell,
  medal,
  profile,

  // Site types (map markers).
  pin,
  wall,
  cave,
  reef,
  wreck,

  // Type of dive.
  diveScuba,
  diveSnorkel,
  diveFreedive,

  // Water entry.
  entryShore,
  entryBoat,
  entryLiveaboard,

  // Water type.
  saltWater,
  freshWater,

  // Body of water.
  ocean,
  sea,
  lake,
  quarry,
  river,
  spring,

  // Breathing gas and cylinder.
  gasAir,
  gasNitrox,
  gasTrimix,
  gasRebreather,
  cylinderSteel,
  cylinderAluminium,

  // Conditions.
  currentLight,
  currentModerate,
  currentStrong,
  surgeLight,
  surgeModerate,
  surgeStrong,
  skyClear,
  skyPartly,
  skyOvercast,
  skyRain,
  skyFog,
  windLight,
  windModerate,
  windStrong,

  // Exposure.
  suitShorty,
  suitWetsuit,
  suitSemiDry,
  suitDry,
  weightLight,
  weightGood,
  weightHeavy,

  // How the dive felt.
  feel1,
  feel2,
  feel3,
  feel4,
  feel5,
  feel6,

  // Measured values.
  eye,
  swell,
  tempAir,
  tempSurface,
  tempBottom,
  gaugeStart,
  gaugeEnd,
  weight,

  // Misc.
  course,
  more,
  none,
  notRecorded,
}

/// Draws a [BenthyoGlyph] at [size] in [color].
class BenthyoIcon extends StatelessWidget {
  const BenthyoIcon({
    super.key,
    required this.glyph,
    this.size = 24,
    this.color,
    this.strokeWidth,
  });

  final BenthyoGlyph glyph;
  final double size;
  final Color? color;

  /// Stroke in the 24-unit grid; the default matches Material's outline set.
  final double? strokeWidth;

  @override
  Widget build(BuildContext context) {
    final ink = color ??
        IconTheme.of(context).color ??
        const Color(0xFF08262E);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GlyphPainter(glyph, ink, strokeWidth ?? 1.9),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color, this.strokeWidth);

  final BenthyoGlyph glyph;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    _c = canvas;
    _s = stroke;
    _f = fill;
    _draw(glyph);
    canvas.restore();
  }

  late Canvas _c;
  late Paint _s;
  late Paint _f;

  // ---------------------------------------------------------------- helpers

  void _line(double x1, double y1, double x2, double y2) =>
      _c.drawLine(Offset(x1, y1), Offset(x2, y2), _s);

  void _poly(List<Offset> points, {bool close = false}) {
    final p = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      p.lineTo(point.dx, point.dy);
    }
    if (close) p.close();
    _c.drawPath(p, _s);
  }

  /// A closed outline: the common case, so the call site does not carry a
  /// second argument past a long literal.
  void _shape(List<Offset> points) => _poly(points, close: true);

  void _circle(double x, double y, double r) =>
      _c.drawCircle(Offset(x, y), r, _s);

  void _dot(double x, double y, double r) =>
      _c.drawCircle(Offset(x, y), r, _f);

  void _rounded(double l, double t, double r, double b, double radius) =>
      _c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(l, t, r, b),
          Radius.circular(radius),
        ),
        _s,
      );

  /// One sine made of quadratics: a crest line, not a fill.
  void _wave(
    double y, {
    double x1 = 3,
    double x2 = 21,
    double amp = 1.6,
    int peaks = 2,
  }) {
    final step = (x2 - x1) / (peaks * 2);
    final p = Path()..moveTo(x1, y);
    for (var i = 0; i < peaks * 2; i++) {
      final cy = i.isEven ? y - amp : y + amp;
      p.quadraticBezierTo(x1 + step * (i + 0.5), cy, x1 + step * (i + 1), y);
    }
    _c.drawPath(p, _s);
  }

  void _sun(double x, double y, double r, {bool rays = true, int? count}) {
    _circle(x, y, r);
    if (!rays) return;
    final n = count ?? 8;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      _line(
        x + math.cos(a) * (r + 1.2),
        y + math.sin(a) * (r + 1.2),
        x + math.cos(a) * (r + 2.4),
        y + math.sin(a) * (r + 2.4),
      );
    }
  }

  void _cloud(double x, double y, {double scale = 1}) {
    final p = Path()
      ..moveTo(x - 6.4 * scale, y + 2.8 * scale)
      ..cubicTo(
        x - 8.4 * scale,
        y + 2.6 * scale,
        x - 8.6 * scale,
        y + 0.2 * scale,
        x - 6.8 * scale,
        y - 0.4 * scale,
      )
      ..cubicTo(
        x - 6.4 * scale,
        y - 3.4 * scale,
        x - 3.2 * scale,
        y - 4.6 * scale,
        x - 1.2 * scale,
        y - 2.8 * scale,
      )
      ..cubicTo(
        x + 1.4 * scale,
        y - 4.6 * scale,
        x + 5.2 * scale,
        y - 3.4 * scale,
        x + 5.4 * scale,
        y - 0.6 * scale,
      )
      ..cubicTo(
        x + 7.6 * scale,
        y - 0.4 * scale,
        x + 7.8 * scale,
        y + 2.8 * scale,
        x + 5.6 * scale,
        y + 2.8 * scale,
      )
      ..close();
    _c.drawPath(p, _s);
  }

  void _arrowUp(double x, double top, double bottom) {
    _line(x, bottom, x, top);
    _line(x, top, x - 1.8, top + 2.4);
    _line(x, top, x + 1.8, top + 2.4);
  }

  /// A cylinder with a valve. A band across the body is the stripe divers put
  /// on a nitrox tank; three dots mark trimix. Counts of ticks are not used
  /// here: at 25 px they read as texture, not as a number.
  void _tank({bool band = false, bool triangle = false, bool loop = false}) {
    _rounded(8.6, 8.0, 15.4, 20.8, 2.8);
    _line(12, 8.0, 12, 5.8);
    _rounded(10.2, 3.6, 13.8, 5.8, 0.9);
    if (band) {
      // A solid stripe, not two hairlines: at 25 px two 1.9-unit lines read as
      // texture and every gas card looked like plain air.
      _c.drawRect(const Rect.fromLTRB(9.35, 12.2, 14.65, 14.9), _f);
    }
    if (triangle) {
      // Markers sit outside the body on opposite sides, so "marked" reads at a
      // glance even where the mark itself is only a few pixels.
      _c.drawPath(
        Path()
          ..moveTo(5.4, 8.0)
          ..lineTo(2.6, 13.6)
          ..lineTo(8.2, 13.6)
          ..close(),
        _f,
      );
    }
    if (loop) {
      _circle(18.0, 9.2, 3.1);
      _line(15.8, 11.2, 14.8, 12.8);
    }
  }

  /// A wetsuit hanging straight down: shoulders, neckline, two legs. At 25 px
  /// the only reliable difference between garments is how far the mass reaches
  /// and which marks are solid, so a hood and a pair of boots are filled.
  /// A suit as a hanging garment: shoulders, collar, a hem. No arms and no
  /// separate legs — at 25 px thin limbs turn the silhouette into a tooth, and
  /// a robe reads as clothing at any size. What changes between garments is
  /// how far the hem reaches, plus a solid hood and a solid cuff.
  void _suit({bool hood = false, bool solid = false, double hem = 20.8}) {
    final p = Path()
      ..moveTo(7.6, 5.2)
      ..lineTo(9.4, 5.2)
      ..cubicTo(10.0, 6.6, 14.0, 6.6, 14.6, 5.2)
      ..lineTo(16.4, 5.2)
      ..lineTo(17.6, hem)
      ..lineTo(12.9, hem)
      ..lineTo(12.0, hem - 2.6)
      ..lineTo(11.1, hem)
      ..lineTo(6.4, hem)
      ..close();
    // A drysuit is drawn solid: at 25 px one dot more or less is invisible,
    // while filled against outline is the loudest difference the set allows.
    _c.drawPath(p, solid ? _f : _s);
    if (!solid) {
      // A front zip: without it the outline reads as a vase.
      _line(12.0, 7.0, 12.0, hem - 2.0);
    }
    if (hood) _dot(12, 3.4, 2.3);
  }

  /// A shorty: the same garment with the hem above the knee.
  void _shorty() {
    const hem = 15.6;
    final p = Path()
      ..moveTo(7.6, 5.2)
      ..lineTo(9.4, 5.2)
      ..cubicTo(10.0, 6.6, 14.0, 6.6, 14.6, 5.2)
      ..lineTo(16.4, 5.2)
      ..lineTo(17.2, hem)
      ..lineTo(12.8, hem)
      ..lineTo(12.0, hem - 2.2)
      ..lineTo(11.2, hem)
      ..lineTo(6.8, hem)
      ..close();
    _c.drawPath(p, _s);
    _line(12.0, 7.0, 12.0, hem - 1.8);
  }

  /// Lead on a belt: a block with the strap running off to the left, which says
  /// "weight belt" instead of "dumbbell". The arrows above carry the feel,
  /// because a block that only grows a few units reads as the same block.
  void _lead(double w, double h, {int arrow = 0}) {
    final left = 12 - w / 2;
    final right = 12 + w / 2;
    final top = 20.4 - h;
    _line(2.6, 20.4 - h / 2, left + 0.4, 20.4 - h / 2);
    _rounded(left, top, right, 20.4, 1.4);
    if (arrow == 1) {
      _line(12, 12.4, 12, 5.0);
      _line(12, 5.0, 9.8, 7.4);
      _line(12, 5.0, 14.2, 7.4);
    } else if (arrow == -1) {
      _line(12, 5.0, 12, 12.4);
      _line(12, 12.4, 9.8, 10.0);
      _line(12, 12.4, 14.2, 10.0);
    } else if (arrow == 2) {
      _line(8.4, 6.4, 15.6, 6.4);
      _line(8.4, 10.0, 15.6, 10.0);
    }
  }

  void _face(double mouth) {
    _circle(12, 12, 8.4);
    _dot(9.1, 10.2, 0.9);
    _dot(14.9, 10.2, 0.9);
    if (mouth == 0) {
      _line(9, 15.4, 15, 15.4);
      return;
    }
    final p = Path()..moveTo(8.9, 14.6);
    // Positive mouth curves down (a smile) and negative up (a frown).
    p.quadraticBezierTo(12, 14.6 + mouth, 15.1, 14.6);
    _c.drawPath(p, _s);
  }

  void _thermo({int badge = 0}) {
    // One capsule and one bulb: the double-walled tube of the old drawing
    // turned into a smudge at 22 px.
    _rounded(13.2, 4.2, 16.8, 15.2, 1.8);
    _c.drawCircle(const Offset(15, 17.6), 3.0, _f);
    _circle(15, 17.6, 3.0);
    if (badge == 0) {
      _sun(5.6, 8.0, 1.7, count: 4);
    } else if (badge == 1) {
      _wave(15.8, x1: 2.4, x2: 9.6, amp: 1.2, peaks: 1);
      _wave(19.4, x1: 2.4, x2: 9.6, amp: 1.2, peaks: 1);
    } else {
      _line(6.0, 5.4, 6.0, 15.6);
      _line(6.0, 15.6, 4.2, 13.0);
      _line(6.0, 15.6, 7.8, 13.0);
    }
  }

  /// The needle is the reading: full on start, low on end, so the two cards do
  /// not look like the same gauge twice.
  void _gauge(double needleAngle) {
    _circle(12, 12, 8.3);
    final a = needleAngle;
    _line(12, 12, 12 + math.cos(a) * 5.4, 12 + math.sin(a) * 5.4);
    _dot(12, 12, 1.0);
  }

  // ---------------------------------------------------------------- glyphs

  void _draw(BenthyoGlyph g) {
    switch (g) {
      case BenthyoGlyph.compass:
        _circle(12, 12, 8.4);
        _shape(const [
          Offset(12, 3.8),
          Offset(15.0, 12),
          Offset(12, 20.2),
          Offset(9.0, 12),
        ]);
        // The north half filled is what makes a needle read as a compass
        // rather than a leaf.
        _c.drawPath(
          Path()
            ..moveTo(12, 3.8)
            ..lineTo(15.0, 12)
            ..lineTo(9.0, 12)
            ..close(),
          _f,
        );

      case BenthyoGlyph.logbook:
        _rounded(4.4, 3.6, 19.6, 20.4, 1.8);
        _line(8.8, 4.4, 8.8, 19.6);
        _line(11.0, 8.2, 17.2, 8.2);
        _line(11.0, 11.4, 15.8, 11.4);
        _line(11.0, 14.6, 16.6, 14.6);

      case BenthyoGlyph.fish:
        final p = Path()
          ..moveTo(4.0, 12)
          ..cubicTo(6.4, 8.0, 11.2, 7.0, 15.0, 9.4)
          ..lineTo(20.0, 6.4)
          ..lineTo(19.2, 12)
          ..lineTo(20.0, 17.6)
          ..lineTo(15.0, 14.6)
          ..cubicTo(11.2, 17.0, 6.4, 16.0, 4.0, 12)
          ..close();
        _c.drawPath(p, _s);
        _dot(7.6, 11.0, 0.85);

      case BenthyoGlyph.shell:
        // A scallop fan: the ribs are what make it a shell at 17 px, where the
        // spiral version read as an at-sign.
        final p = Path()
          ..moveTo(12.0, 20.6)
          ..cubicTo(6.4, 19.0, 3.4, 15.4, 3.6, 11.6)
          ..cubicTo(3.8, 7.2, 7.4, 3.8, 12.0, 3.8)
          ..cubicTo(16.6, 3.8, 20.2, 7.2, 20.4, 11.6)
          ..cubicTo(20.6, 15.4, 17.6, 19.0, 12.0, 20.6)
          ..close();
        _c.drawPath(p, _s);
        _line(12.0, 20.2, 12.0, 4.4);
        _line(12.0, 20.2, 7.4, 5.6);
        _line(12.0, 20.2, 16.6, 5.6);

      case BenthyoGlyph.medal:
        // A trophy, not a medal: a leaderboard trophy is read instantly at
        // 21 px, where a star on a disc turns into a dot.
        final cup = Path()
          ..moveTo(7.0, 4.4)
          ..lineTo(17.0, 4.4)
          ..lineTo(16.4, 10.2)
          ..cubicTo(16.0, 13.4, 13.6, 15.4, 12.0, 15.4)
          ..cubicTo(10.4, 15.4, 8.0, 13.4, 7.6, 10.2)
          ..close();
        _c.drawPath(cup, _s);
        final left = Path()
          ..moveTo(7.2, 5.8)
          ..cubicTo(4.2, 5.0, 3.2, 7.6, 5.2, 9.0)
          ..cubicTo(6.0, 9.6, 6.8, 9.6, 7.4, 9.4);
        final right = Path()
          ..moveTo(16.8, 5.8)
          ..cubicTo(19.8, 5.0, 20.8, 7.6, 18.8, 9.0)
          ..cubicTo(18.0, 9.6, 17.2, 9.6, 16.6, 9.4);
        _c.drawPath(left, _s);
        _c.drawPath(right, _s);
        _line(12, 15.4, 12, 18.2);
        _rounded(8.2, 18.2, 15.8, 20.6, 0.8);

      case BenthyoGlyph.profile:
        _circle(12, 8.6, 3.7);
        final p = Path()
          ..moveTo(4.4, 20.6)
          ..cubicTo(5.0, 16.4, 8.0, 14.4, 12, 14.4)
          ..cubicTo(16.0, 14.4, 19.0, 16.4, 19.6, 20.6);
        _c.drawPath(p, _s);

      case BenthyoGlyph.pin:
        _circle(12, 9.5, 4.6);
        _line(8.6, 12.6, 12, 20.4);
        _line(15.4, 12.6, 12, 20.4);
        _dot(12, 9.5, 1.1);

      case BenthyoGlyph.wall:
        _line(7.5, 4, 7.5, 20);
        _line(16.5, 4, 16.5, 20);
        _line(7.5, 9, 16.5, 12);
        _line(7.5, 15, 16.5, 18);

      case BenthyoGlyph.cave:
        final cave = Path()
          ..moveTo(4.5, 20)
          ..lineTo(4.5, 11)
          ..cubicTo(4.5, 6.4, 8.0, 4.2, 12, 4.2)
          ..cubicTo(16.0, 4.2, 19.5, 6.4, 19.5, 11)
          ..lineTo(19.5, 20);
        _c.drawPath(cave, _s);
        final mouth = Path()
          ..moveTo(9.2, 20)
          ..lineTo(9.2, 13.2)
          ..cubicTo(9.2, 10.6, 10.5, 9.2, 12, 9.2)
          ..cubicTo(13.5, 9.2, 14.8, 10.6, 14.8, 13.2)
          ..lineTo(14.8, 20);
        _c.drawPath(mouth, _s);

      case BenthyoGlyph.reef:
        _line(12, 20.4, 12, 11);
        _line(12, 14, 7.4, 8.6);
        _line(12, 12.4, 16.6, 7.4);
        _line(7.4, 8.6, 6.2, 5.2);
        _line(16.6, 7.4, 17.4, 4.6);
        _line(12, 11, 12, 5.4);

      case BenthyoGlyph.wreck:
        _poly(const [
          Offset(4, 12.5),
          Offset(20, 12.5),
          Offset(17.6, 17.5),
          Offset(6.4, 17.5),
        ], close: true,);
        _line(12, 12.5, 12, 5);
        _line(12, 7.5, 16.5, 10.5);
        _line(4, 20.4, 8, 19);
        _line(10, 20.4, 13, 19);
        _line(16, 20.4, 19, 19);

      case BenthyoGlyph.diveScuba:
        // Tank first and tall: the tank is what says "scuba", so the hose is a
        // second reading, not the silhouette.
        _rounded(6.6, 8.8, 12.8, 20.8, 2.4);
        _line(9.7, 8.8, 9.7, 6.4);
        _rounded(8.0, 4.4, 11.4, 6.4, 0.9);
        final hose = Path()
          ..moveTo(11.0, 5.4)
          ..cubicTo(15.0, 6.2, 16.6, 8.6, 17.2, 11.2);
        _c.drawPath(hose, _s);
        _rounded(15.8, 10.8, 20.2, 13.6, 1.1);

      case BenthyoGlyph.diveSnorkel:
        // A wide mask with a strap stub, and the snorkel rising past the right
        // lens with an open, curved top.
        _rounded(2.6, 11.0, 12.4, 17.8, 2.4);
        _line(0.9, 13.0, 2.6, 13.0);
        final tube = Path()
          ..moveTo(11.4, 12.2)
          ..cubicTo(13.2, 11.0, 13.8, 8.0, 14.2, 6.0)
          ..cubicTo(14.6, 4.0, 17.6, 3.8, 18.6, 5.8);
        _c.drawPath(tube, _s);

      case BenthyoGlyph.diveFreedive:
        // A fin, wide blade and narrow pocket, laid at an angle so the
        // silhouette reads as equipment rather than as a bottle or a razor.
        _c.save();
        _c.translate(12, 12);
        _c.rotate(0.62);
        _c.translate(-12, -12);
        _rounded(9.8, 2.4, 14.2, 7.2, 1.5);
        _line(9.8, 4.4, 14.2, 4.4);
        final blade = Path()
          ..moveTo(9.8, 7.2)
          ..lineTo(5.8, 14.4)
          ..cubicTo(5.2, 15.8, 5.6, 17.2, 6.8, 17.6)
          ..cubicTo(9.8, 18.4, 14.2, 18.4, 17.2, 17.6)
          ..cubicTo(18.4, 17.2, 18.8, 15.8, 18.2, 14.4)
          ..lineTo(14.2, 7.2)
          ..close();
        _c.drawPath(blade, _s);
        _line(12.0, 9.4, 12.0, 17.0);
        _c.restore();

      case BenthyoGlyph.entryShore:
        final beach = Path()
          ..moveTo(2.8, 20.6)
          ..cubicTo(4.0, 16.0, 6.6, 13.6, 10.4, 12.4);
        _c.drawPath(beach, _s);
        _wave(16.4, x1: 10.2, x2: 21.0, amp: 1.3, peaks: 2);
        _wave(20.4, x1: 7.4, x2: 21.0, amp: 1.3, peaks: 3);

      case BenthyoGlyph.entryBoat:
        _shape(const [
          Offset(3.4, 13.0),
          Offset(20.6, 13.0),
          Offset(17.6, 18.6),
          Offset(6.4, 18.6),
        ]);
        _rounded(8.2, 8.6, 14.6, 13.0, 0.9);
        _line(11.4, 8.6, 11.4, 6.2);
        _wave(21.0, x1: 2.6, x2: 21.4, amp: 1.0, peaks: 3);

      case BenthyoGlyph.entryLiveaboard:
        _shape(const [
          Offset(2.4, 13.4),
          Offset(21.6, 13.4),
          Offset(18.2, 19.0),
          Offset(5.8, 19.0),
        ]);
        _rounded(4.4, 9.8, 9.4, 13.4, 0.7);
        _rounded(10.8, 7.4, 17.0, 13.4, 0.8);
        _dot(8.4, 15.8, 0.9);
        _dot(12.0, 15.8, 0.9);
        _dot(15.6, 15.8, 0.9);
        _wave(21.2, x1: 2.0, x2: 22.0, amp: 1.0, peaks: 3);

      case BenthyoGlyph.saltWater:
        // Salt is a wave, fresh is a drop: the pair PADI uses, and the only one
        // that needs no legend.
        _wave(10.4, x1: 3.6, x2: 20.4, amp: 1.9, peaks: 2);
        _wave(16.4, x1: 3.6, x2: 20.4, amp: 1.9, peaks: 2);

      case BenthyoGlyph.freshWater:
        final p = Path()
          ..moveTo(12, 2.8)
          ..cubicTo(16.0, 8.6, 18.4, 11.4, 18.4, 14.4)
          ..cubicTo(18.4, 17.8, 15.6, 20.6, 12, 20.6)
          ..cubicTo(8.4, 20.6, 5.6, 17.8, 5.6, 14.4)
          ..cubicTo(5.6, 11.4, 8.0, 8.6, 12, 2.8)
          ..close();
        _c.drawPath(p, _s);

      case BenthyoGlyph.ocean:
        // A breaking wave: the curl is what tells open water from the three
        // calm lines of "sea". The filled whale fluke read as two petals.
        final p = Path()
          ..moveTo(2.8, 19.4)
          ..cubicTo(3.2, 12.8, 8.0, 7.0, 14.2, 7.0)
          ..cubicTo(18.0, 7.0, 20.6, 9.4, 20.6, 12.2)
          ..cubicTo(20.6, 14.4, 19.0, 15.8, 17.2, 15.8)
          ..cubicTo(15.8, 15.8, 14.8, 14.8, 14.8, 13.6)
          ..cubicTo(14.8, 12.6, 15.6, 11.8, 16.6, 11.8);
        _c.drawPath(p, _s);
        _wave(20.0, x1: 3.4, x2: 20.4, amp: 1.2, peaks: 3);

      case BenthyoGlyph.sea:
        _wave(8.6, amp: 2.2, peaks: 2);
        _wave(15.6, amp: 2.2, peaks: 2);
        _wave(20.4, x1: 5, x2: 19, amp: 1.4, peaks: 2);

      case BenthyoGlyph.lake:
        // Mountains over still water: the mountains alone read as "terrain".
        _shape(const [
          Offset(2.6, 14.6),
          Offset(8.6, 5.4),
          Offset(12.0, 10.6),
          Offset(14.6, 7.4),
          Offset(21.4, 14.6),
        ]);
        _wave(18.2, x1: 3.0, x2: 21.0, amp: 1.2, peaks: 3);
        _wave(21.2, x1: 4.6, x2: 19.4, amp: 1.0, peaks: 2);

      case BenthyoGlyph.quarry:
        _shape(const [
          Offset(2.8, 19.4),
          Offset(2.8, 8.2),
          Offset(6.6, 5.0),
          Offset(10.6, 5.0),
          Offset(10.6, 10.0),
          Offset(14.2, 10.0),
          Offset(14.2, 14.0),
          Offset(17.4, 14.0),
          Offset(17.4, 19.4),
        ]);
        _wave(20.6, x1: 4.2, x2: 21.4, amp: 1.1, peaks: 3);

      case BenthyoGlyph.river:
        // Two banks bending together: the ends of both curves run flat, which
        // is what stops the pair reading as two slashes.
        final a = Path()
          ..moveTo(2.8, 20.8)
          ..cubicTo(9.0, 20.4, 12.8, 18.0, 12.4, 14.2)
          ..cubicTo(12.0, 10.4, 8.4, 8.0, 3.0, 5.4);
        final b = Path()
          ..moveTo(8.4, 21.4)
          ..cubicTo(13.6, 20.2, 17.4, 17.4, 16.8, 13.6)
          ..cubicTo(16.2, 9.6, 13.6, 7.6, 9.4, 6.2);
        _c.drawPath(a, _s);
        _c.drawPath(b, _s);

      case BenthyoGlyph.spring:
        // Bubbles rising off a waterline: a spring is an upwelling.
        _line(3.0, 20.8, 21.0, 20.8);
        _circle(8.6, 16.0, 1.4);
        _circle(12.6, 11.6, 1.9);
        _circle(15.6, 5.8, 2.4);

      case BenthyoGlyph.gasAir:
        _tank();

      case BenthyoGlyph.gasNitrox:
        _tank(band: true);

      case BenthyoGlyph.gasTrimix:
        _tank(triangle: true);

      case BenthyoGlyph.gasRebreather:
        _tank(loop: true);

      case BenthyoGlyph.cylinderSteel:
        _c.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(8.6, 8.0, 15.4, 20.8),
            const Radius.circular(2.8),
          ),
          _f,
        );
        _line(12, 8.0, 12, 5.8);
        _rounded(10.2, 3.6, 13.8, 5.8, 0.9);

      case BenthyoGlyph.cylinderAluminium:
        _rounded(8.6, 8.0, 15.4, 20.8, 2.8);
        _line(12, 8.0, 12, 5.8);
        _rounded(10.2, 3.6, 13.8, 5.8, 0.9);
        _line(10.5, 11.4, 10.5, 17.8);

      case BenthyoGlyph.currentLight:
        _wave(12, x1: 4.6, x2: 19.4, amp: 1.5, peaks: 2);

      case BenthyoGlyph.currentModerate:
        _wave(9.0, x1: 4.6, x2: 19.4, amp: 1.4, peaks: 2);
        _wave(15.0, x1: 4.6, x2: 19.4, amp: 1.4, peaks: 2);

      case BenthyoGlyph.currentStrong:
        _wave(7.0, x1: 4.4, x2: 19.6, amp: 1.3, peaks: 2);
        _wave(12.0, x1: 3.4, x2: 20.6, amp: 1.3, peaks: 3);
        _wave(17.0, x1: 4.4, x2: 19.6, amp: 1.3, peaks: 2);

      case BenthyoGlyph.surgeLight:
        _wave(18.4, amp: 1.8, peaks: 2);
        _arrowUp(12, 6.2, 14.6);

      case BenthyoGlyph.surgeModerate:
        _wave(18.4, amp: 1.8, peaks: 2);
        _arrowUp(7.8, 7.6, 14.6);
        _arrowUp(16.2, 7.6, 14.6);

      case BenthyoGlyph.surgeStrong:
        _wave(18.4, amp: 1.8, peaks: 2);
        _arrowUp(5.0, 9.0, 14.6);
        _arrowUp(12.0, 5.6, 14.6);
        _arrowUp(19.0, 9.0, 14.6);

      case BenthyoGlyph.skyClear:
        _sun(12, 12.4, 4.2);

      case BenthyoGlyph.skyPartly:
        _sun(8.4, 8.0, 2.9, count: 5);
        _cloud(13.0, 14.4, scale: 0.92);

      case BenthyoGlyph.skyOvercast:
        _cloud(12, 12.4, scale: 1.12);

      case BenthyoGlyph.skyRain:
        // Slanted drops, kept clear of the cloud so they do not merge into it.
        _cloud(12, 9.6, scale: 0.95);
        _line(8.4, 15.6, 6.8, 19.4);
        _line(12.2, 15.6, 10.6, 19.4);
        _line(16.0, 15.6, 14.4, 19.4);

      case BenthyoGlyph.skyFog:
        _cloud(12, 9.4, scale: 0.9);
        _line(3.6, 16.2, 20.4, 16.2);
        _line(6.4, 19.6, 18.0, 19.6);

      case BenthyoGlyph.windLight:
        final p = Path()
          ..moveTo(2.8, 12.0)
          ..lineTo(13.4, 12.0)
          ..cubicTo(16.4, 12.0, 17.4, 8.2, 14.8, 7.6)
          ..cubicTo(12.8, 7.2, 11.8, 8.8, 12.2, 9.8);
        _c.drawPath(p, _s);

      case BenthyoGlyph.windModerate:
        final a = Path()
          ..moveTo(2.8, 8.4)
          ..lineTo(14.8, 8.4)
          ..cubicTo(17.8, 8.4, 18.8, 4.6, 16.2, 4.0)
          ..cubicTo(14.2, 3.6, 13.2, 5.2, 13.6, 6.2);
        final b = Path()
          ..moveTo(4.6, 16.0)
          ..lineTo(18.0, 16.0)
          ..cubicTo(20.6, 16.0, 21.2, 12.8, 19.0, 12.4)
          ..cubicTo(17.2, 12.1, 16.4, 13.4, 16.8, 14.2);
        _c.drawPath(a, _s);
        _c.drawPath(b, _s);

      case BenthyoGlyph.windStrong:
        final a = Path()
          ..moveTo(2.8, 5.8)
          ..lineTo(13.6, 5.8)
          ..cubicTo(16.2, 5.8, 17.0, 2.6, 14.8, 2.2)
          ..cubicTo(13.2, 1.9, 12.4, 3.2, 12.8, 4.0);
        final b = Path()
          ..moveTo(3.4, 12.0)
          ..lineTo(16.4, 12.0)
          ..cubicTo(19.0, 12.0, 19.8, 8.8, 17.6, 8.4)
          ..cubicTo(16.0, 8.1, 15.2, 9.4, 15.6, 10.2);
        final c = Path()
          ..moveTo(4.4, 18.2)
          ..lineTo(19.2, 18.2)
          ..cubicTo(21.8, 18.2, 22.0, 15.2, 19.8, 15.0)
          ..cubicTo(18.2, 14.9, 17.6, 16.0, 18.0, 16.8);
        _c.drawPath(a, _s);
        _c.drawPath(b, _s);
        _c.drawPath(c, _s);

      case BenthyoGlyph.suitShorty:
        _shorty();

      case BenthyoGlyph.suitWetsuit:
        _suit();

      case BenthyoGlyph.suitSemiDry:
        _suit(hood: true);

      case BenthyoGlyph.suitDry:
        _suit(hood: true, solid: true);

      case BenthyoGlyph.weightLight:
        _lead(8.4, 6.4, arrow: 1);

      case BenthyoGlyph.weightGood:
        _lead(11.6, 8.4, arrow: 2);

      case BenthyoGlyph.weightHeavy:
        _lead(14.8, 10.4, arrow: -1);

      case BenthyoGlyph.feel1:
        _face(3.6);

      case BenthyoGlyph.feel2:
        _face(2.4);

      case BenthyoGlyph.feel3:
        _face(1.0);

      case BenthyoGlyph.feel4:
        _face(0);

      case BenthyoGlyph.feel5:
        _face(-1.6);

      case BenthyoGlyph.feel6:
        _face(-3.0);

      case BenthyoGlyph.eye:
        final p = Path()
          ..moveTo(2.8, 12)
          ..cubicTo(6.2, 6.6, 17.8, 6.6, 21.2, 12)
          ..cubicTo(17.8, 17.4, 6.2, 17.4, 2.8, 12)
          ..close();
        _c.drawPath(p, _s);
        _circle(12, 12, 3.2);
        _dot(12, 12, 1.2);

      case BenthyoGlyph.swell:
        // A wave with a measured height beside it: the value is a height, and
        // a double arrow reads as "measure" where bracket ticks read as a stray
        // "I" at 25 px.
        _wave(19.6, x1: 8.4, x2: 21.2, amp: 2.0, peaks: 1);
        _line(4.6, 6.0, 4.6, 16.4);
        _line(4.6, 6.0, 2.8, 8.0);
        _line(4.6, 6.0, 6.4, 8.0);
        _line(4.6, 16.4, 2.8, 14.4);
        _line(4.6, 16.4, 6.4, 14.4);

      case BenthyoGlyph.tempAir:
        _thermo();

      case BenthyoGlyph.tempSurface:
        _thermo(badge: 1);

      case BenthyoGlyph.tempBottom:
        _thermo(badge: 2);

      case BenthyoGlyph.gaugeStart:
        _gauge(-math.pi * 0.25);

      case BenthyoGlyph.gaugeEnd:
        _gauge(math.pi * 0.95);

      case BenthyoGlyph.weight:
        _lead(12.0, 9.2);

      case BenthyoGlyph.course:
        _shape(const [
          Offset(12, 3.6),
          Offset(21.0, 8.0),
          Offset(12, 12.4),
          Offset(3.0, 8.0),
        ]);
        final base = Path()
          ..moveTo(7.2, 10.4)
          ..lineTo(7.2, 14.2)
          ..cubicTo(7.2, 16.6, 16.8, 16.6, 16.8, 14.2)
          ..lineTo(16.8, 10.4);
        _c.drawPath(base, _s);

      case BenthyoGlyph.more:
        _dot(5.6, 12, 1.5);
        _dot(12, 12, 1.5);
        _dot(18.4, 12, 1.5);

      case BenthyoGlyph.none:
        _circle(12, 12, 8.4);
        _line(6.1, 6.1, 17.9, 17.9);

      case BenthyoGlyph.notRecorded:
        _line(5.6, 12, 18.4, 12);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph ||
      old.color != color ||
      old.strokeWidth != strokeWidth;
}
