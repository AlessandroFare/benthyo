import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../sound/app_sound.dart';
import '../theme/app_theme.dart';

/// What Nudi is doing. The mood shapes the same looping motion (hop, tilt,
/// droop, sleep) instead of swapping drawings, so the character stays one
/// animal at every size.
enum MascotMood { idle, hello, think, celebrate, oops, sleep }

/// Nudi's colours. The defaults are the app's own palette: teal body, cyan
/// rim, coral gills — the brand, not a stock sea slug.
@immutable
class MascotPalette {
  const MascotPalette({
    this.outline = AppColors.ink, // #08262E
    this.body = AppColors.deep, // #0E7C86
    this.bodySoft = const Color(0xFF1C8C95),
    this.bodyLight = const Color(0xFF2A9DA3),
    this.flankFront = const Color(0xFF0A6C76),
    this.flankBack = const Color(0xFF075A63),
    this.rim = AppColors.data, // #67E0D2
    this.shine = const Color(0xFFA8F2E9),
    this.stalk = const Color(0xFF0E7C86),
    this.stalkLight = const Color(0xFF2A9DA3),
    this.stalkShade = const Color(0xFF075A63),
    this.gill = AppColors.signal, // #FF7A55
    this.gillLight = const Color(0xFFFF9878),
    this.gillGlow = const Color(0xFFFFB49B),
    this.gillShade = const Color(0xFFE85F3C),
    this.gillDeep = const Color(0xFFC94A2B),
    this.foot = const Color(0xFF0B707A),
    this.footLight = const Color(0xFF157F89),
    this.footShade = const Color(0xFF075A63),
    this.spot = AppColors.signal,
    this.eye = AppColors.ink,
    this.eyeGlint = const Color(0xFFBFF3EE),
  });

  /// The one palette the app uses.
  static const brand = MascotPalette();

  final Color outline;
  final Color body;
  final Color bodySoft;
  final Color bodyLight;
  final Color flankFront;
  final Color flankBack;
  final Color rim;
  final Color shine;
  final Color stalk;
  final Color stalkLight;
  final Color stalkShade;
  final Color gill;
  final Color gillLight;
  final Color gillGlow;
  final Color gillShade;
  final Color gillDeep;
  final Color foot;
  final Color footLight;
  final Color footShade;
  final Color spot;
  final Color eye;
  final Color eyeGlint;

  List<Color> get _all => [
        outline, body, bodySoft, bodyLight, flankFront, flankBack, rim, //
        shine, stalk, stalkLight, stalkShade, gill, gillLight, gillGlow,
        gillShade, gillDeep, foot, footLight, footShade, spot, eye, eyeGlint,
      ];

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! MascotPalette) return false;
    final a = _all;
    final b = other._all;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_all);
}

/// Nudi, Benthyo's nudibranch, drawn in code so it is sharp from 32 to 320 px
/// and moves without an image asset.
///
/// The conformation is the wide, flat Spanish-dancer body: one low mantle with
/// a pointed tail, two tall clubbed rhinophores, and the gill plume along the
/// back. One signature feature — the coral plume — opens when it is pleased.
///
/// ```dart
/// const BenthyoMascot(mood: MascotMood.hello, width: 220)
/// ```
class BenthyoMascot extends StatefulWidget {
  const BenthyoMascot({
    super.key,
    this.mood = MascotMood.idle,
    this.width = 280,
    this.palette = MascotPalette.brand,
    this.animate = true,
    this.showSpots = true,
    this.showShadow = false,
    this.semanticLabel = 'Nudi, the Benthyo nudibranch',
  }) : assert(width > 0);

  /// Width / height of the drawing.
  static const double aspectRatio = 1170 / 715;

  final MascotMood mood;
  final double width;
  final MascotPalette palette;

  /// Float, rhinophore sway, gill breathing and the blink. Turned off by
  /// itself when the system asks for reduced motion.
  final bool animate;

  final bool showSpots;

  /// A soft shadow under the animal, for use on a flat ground.
  final bool showShadow;

  final String semanticLabel;

  /// Test-only hook: a poke calls this. A paint is invisible to a widget test.
  @visibleForTesting
  static void Function()? debugOnTickle;

  @override
  State<BenthyoMascot> createState() => _BenthyoMascotState();
}

class _BenthyoMascotState extends State<BenthyoMascot>
    with TickerProviderStateMixin {
  late final AnimationController _controller;

  /// One-shot reaction to a poke, kept apart from the four-second idle loop.
  late final AnimationController _tickle;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    _tickle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(BenthyoMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.animate && !reduced) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
      _controller.value = 0; // resting pose
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _tickle.dispose();
    super.dispose();
  }

  /// A poke: crouch, hop, land. An Easter egg, so it stays out of the semantics
  /// tree and never competes with a real control. Reduced motion keeps the
  /// sound and the haptic and drops the movement.
  void _tickleNudi() {
    BenthyoMascot.debugOnTickle?.call();
    AppSound.play(SoundMoment.notify);
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!reduced) _tickle.forward(from: 0);
  }

  /// Vertical offset and stretch for [t] in 0..1. Identity at rest.
  (double, double) _hopPose(double t) {
    if (t <= 0) return (0, 1);
    if (t < 0.22) {
      final k = t / 0.22;
      return (3 * k, 1 - 0.04 * k); // gather
    }
    if (t < 0.72) {
      final arc = math.sin((t - 0.22) / 0.5 * math.pi);
      return (3 - 15 * arc, 1 + 0.03 * arc); // air
    }
    final settle = math.sin((t - 0.72) / 0.28 * math.pi);
    return (0, 1 - 0.035 * settle); // land
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // A decorative poke, not an action for assistive tech.
        excludeFromSemantics: true,
        onTap: _tickleNudi,
        child: SizedBox(
          width: widget.width,
          height: widget.width / BenthyoMascot.aspectRatio,
          child: AnimatedBuilder(
            animation: _tickle,
            builder: (context, child) {
              final (dy, stretch) = _hopPose(_tickle.value);
              return Transform.translate(
                offset: Offset(0, dy),
                child: Transform.scale(
                  scaleX: stretch,
                  scaleY: 2 - stretch,
                  alignment: Alignment.bottomCenter,
                  child: child,
                ),
              );
            },
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _NudiPainter(
                  animation: _controller,
                  mood: widget.mood,
                  palette: widget.palette,
                  showSpots: widget.showSpots,
                  showShadow: widget.showShadow,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NudiPainter extends CustomPainter {
  _NudiPainter({
    required this.animation,
    required this.mood,
    required this.palette,
    required this.showSpots,
    required this.showShadow,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final MascotMood mood;
  final MascotPalette palette;
  final bool showSpots;
  final bool showShadow;

  /// The drawing box. Keep it in step with [BenthyoMascot.aspectRatio].
  static const Rect _viewBox = Rect.fromLTWH(200, 155, 1170, 715);
  static const double _outlineWidth = 10.5;
  static const Offset _pivot = Offset(700, 800);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final scale = math.min(
      size.width / _viewBox.width,
      size.height / _viewBox.height,
    );

    canvas.save();
    canvas.translate(
      (size.width - _viewBox.width * scale) / 2,
      (size.height - _viewBox.height * scale) / 2,
    );
    canvas.scale(scale);
    canvas.translate(-_viewBox.left, -_viewBox.top);

    final t = animation.value;
    final wave = math.sin(t * 2 * math.pi);

    if (showShadow) _drawShadow(canvas, wave);

    // The mood, as a handful of numbers on the same body.
    var lift = -7.0 * wave;
    var lean = 0.0;
    var squash = 1.0;
    var swaySpeed = 1.0;
    var closed = 0.0;
    var gillOpen = 1.0;

    switch (mood) {
      case MascotMood.idle:
        break;
      case MascotMood.hello:
        lift = -7.0 * wave - 8.0;
        lean = -0.03 + 0.012 * wave;
        gillOpen = 1.18;
        swaySpeed = 1.5;
        break;
      case MascotMood.think:
        lift = -5.0 * wave;
        lean = 0.035;
        gillOpen = 0.72;
        swaySpeed = 0.6;
        break;
      case MascotMood.celebrate:
        final hop = math.sin(t * 4 * math.pi).abs();
        lift = -7.0 * wave - 20.0 * hop;
        lean = 0.02 * math.sin(t * 4 * math.pi);
        // Stretch on the way up, squash on landing.
        squash = 1 + 0.035 * (hop - 0.5);
        gillOpen = 1.3;
        swaySpeed = 2.0;
        break;
      case MascotMood.oops:
        lift = 3.0;
        lean = 0.06;
        squash = 0.965;
        gillOpen = 0.6;
        swaySpeed = 0.5;
        closed = 0.35;
        break;
      case MascotMood.sleep:
        lift = -4.0 * wave;
        lean = 0.01;
        swaySpeed = 0.35;
        gillOpen = 0.78;
        closed = 1.0;
        break;
    }

    canvas.save();
    canvas.translate(_pivot.dx, _pivot.dy);
    canvas.rotate(lean);
    canvas.scale(squash, 2 - squash);
    canvas.translate(-_pivot.dx, -_pivot.dy - lift);

    _drawGills(canvas, math.sin(t * 4 * math.pi) * swaySpeed, gillOpen);
    _drawFoot(canvas);
    _drawMantle(canvas);
    _drawStalks(canvas, t, swaySpeed);
    _drawEyes(canvas, _blinkAmount(t), closed);
    canvas.restore();

    canvas.restore();
  }

  /// 0 = eyes open, 1 = shut.
  double _blinkAmount(double t) {
    const start = 0.88;
    const length = 0.06;
    if (t < start || t > start + length) return 0;
    return math.sin((t - start) / length * math.pi);
  }

  void _drawShadow(Canvas canvas, double wave) {
    final shadow = Paint()
      ..color = palette.outline.withValues(alpha: 0.14)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(720, 855),
        width: 760 - 30 * wave,
        height: 24,
      ),
      shadow,
    );
  }

  void _drawGills(Canvas canvas, double sway, double open) {
    // Each plume turns a little further out as the fan opens, and the front
    // one the other way, so the plume reads as one organ and not three fins.
    final spread = (open - 1) * 0.14;
    _rotated(canvas, const Offset(900, 560), 0.014 * sway, () {
      _rotated(canvas, const Offset(1190, 560), spread, () {
        _drawGill(canvas, _gillsBack, () {
          _fill(canvas, _gillShadeD, palette.gillShade);
        });
      });
      _rotated(canvas, const Offset(1120, 520), spread * 0.5, () {
        _drawGill(canvas, _gillsMiddle, () {
          _fill(canvas, _gillShadeC, palette.gillShade);
          _oval(canvas, 1180, 455, 9, 15, -10, palette.gillGlow);
          _oval(canvas, 1171, 476, 5, 6, 0, palette.gillShade);
        });
      });
      _rotated(canvas, const Offset(860, 500), -spread, () {
        _drawGill(canvas, _gillsFront, () {
          _fill(canvas, _gillGlowA, palette.gillLight);
          _fill(canvas, _gillShadeA, palette.gillShade);
          _fill(canvas, _gillDeepA, palette.gillDeep);
          _fill(canvas, _gillShadeB, palette.gillShade);
          _oval(canvas, 924, 290, 13, 22, -22, palette.gillGlow);
          _oval(canvas, 931, 338, 7, 10, -15, palette.gillGlow);
          _oval(canvas, 915, 328, 6, 7, 0, palette.gillShade);
          _oval(canvas, 921, 345, 4, 6, 0, palette.gillGlow);
          _oval(canvas, 1086, 389, 6, 7, 0, palette.gillShade);
          _oval(canvas, 1083, 404, 5, 5, 0, palette.gillShade);
          _oval(canvas, 1094, 400, 5, 7, 0, palette.gillGlow);
          _oval(canvas, 1012, 438, 9, 13, 20, palette.gillDeep);
        });
      });
    });
  }

  void _drawGill(Canvas canvas, Path shape, VoidCallback details) {
    canvas.drawPath(
      shape,
      Paint()
        ..shader = ui.Gradient.linear(
          shape.getBounds().bottomLeft,
          shape.getBounds().topRight,
          [palette.gill, palette.gillLight],
        ),
    );

    canvas.save();
    canvas.clipPath(shape);
    details();
    canvas.restore();

    _stroke(canvas, shape);
  }

  void _drawFoot(Canvas canvas) {
    _fill(canvas, _foot, palette.foot);

    canvas.save();
    canvas.clipPath(_foot);
    _fill(canvas, _footStripe, palette.footLight);
    _fill(canvas, _footLowShade, palette.footShade);
    _fill(canvas, _footTailShade, palette.footShade);
    if (showSpots) {
      _oval(canvas, 633, 772, 21, 17, 30, palette.footShade);
      _oval(canvas, 534, 798, 13, 10, 20, palette.footShade);
      _oval(canvas, 1133, 732, 9, 8, 0, palette.footShade);
      _oval(canvas, 1323, 688, 6, 12, 30, palette.footShade);
    }
    canvas.restore();

    _stroke(canvas, _foot);
    _stroke(canvas, _footCrease, width: 8);
  }

  void _drawMantle(Canvas canvas) {
    // _mantle is deliberately left open: fill and clip close it on their own,
    // while the outline keeps the stroke under the muzzle free.
    _fill(canvas, _mantle, palette.body);

    canvas.save();
    canvas.clipPath(_mantle);
    _fill(canvas, _headRing, palette.bodySoft);
    _fill(canvas, _crown, palette.bodyLight);
    // A thin light along the upper profile.
    _stroke(canvas, _topLine, color: palette.rim, width: 30);
    _fill(canvas, _foldShade, palette.flankFront);
    canvas.drawPath(
      _flank,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(420, 680),
          const Offset(860, 680),
          [palette.flankFront, palette.flankBack],
        ),
    );
    _fill(canvas, _rim, palette.rim);

    if (showSpots) {
      // Dark spots on the flank.
      _oval(canvas, 755, 652, 46, 20, -12, palette.flankBack);
      _oval(canvas, 844, 625, 14, 9, -18, palette.flankBack);
      _oval(canvas, 917, 617, 9, 7, -15, palette.flankBack);
      _oval(canvas, 994, 593, 37, 19, -9, palette.flankBack);
      _oval(canvas, 362, 550, 17, 32, -15, palette.flankFront);
      _oval(canvas, 393, 605, 9, 13, -35, palette.flankFront);
      // Faint spots on the back.
      _oval(canvas, 806, 525, 54, 21, -15, palette.body);
      _oval(canvas, 1006, 508, 10, 8, 0, palette.bodySoft);
      _oval(canvas, 905, 514, 11, 6, -10, palette.bodySoft);
      // Three in the signal colour: the animal's own marking.
      _oval(canvas, 445, 531, 14, 17, 0, palette.spot);
      _oval(canvas, 444, 584, 6, 7, 0, palette.spot);
      _oval(canvas, 720, 560, 9, 7, -12, palette.spot);
    }

    // Highlights.
    _oval(canvas, 444, 470, 36, 18, -14, palette.shine);
    _oval(canvas, 657, 501, 27, 12, 27, palette.shine);
    _oval(canvas, 677, 522, 11, 7, 30, palette.shine);
    _oval(canvas, 790, 472, 53, 17, -3, palette.shine);
    _oval(canvas, 953, 488, 28, 13, 20, palette.shine);
    canvas.restore();

    _stroke(canvas, _mantle);
    _stroke(canvas, _chin);
    _stroke(canvas, _headFold);
  }

  void _drawStalks(Canvas canvas, double t, double speed) {
    // Rhinophores: different frequencies, so they never move in sync.
    final left = 0.045 * speed * math.sin(t * 4 * math.pi);
    final right = 0.035 * speed * math.sin(t * 6 * math.pi);

    _rotated(canvas, const Offset(328, 493), left, () {
      // The base fades into the back's colour, with no outline.
      canvas.drawPath(
        _leftStalk,
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(312, 470),
            const Offset(336, 512),
            [palette.stalk, palette.bodySoft],
          ),
      );
      canvas.save();
      canvas.clipPath(_leftStalk);
      _oval(canvas, 262, 292, 30, 48, -25, palette.stalkLight);
      _fill(canvas, _leftStalkShade, palette.stalkShade);
      canvas.restore();
      _stroke(canvas, _leftStalkLine);
      _oval(canvas, 274, 290, 10, 17, -28, palette.shine);
      _oval(canvas, 291, 325, 6, 10, -25, palette.shine);
    });

    _rotated(canvas, const Offset(548, 495), right, () {
      _fill(canvas, _rightStalk, palette.stalk);
      canvas.save();
      canvas.clipPath(_rightStalk);
      _oval(canvas, 590, 240, 42, 72, -15, palette.stalkLight);
      _fill(canvas, _rightStalkShade, palette.stalkShade);
      canvas.restore();
      _stroke(canvas, _rightStalk);
      _oval(canvas, 593, 229, 12, 20, -20, palette.shine);
      _oval(canvas, 607, 267, 7, 11, -15, palette.shine);
    });
  }

  void _drawEyes(Canvas canvas, double blink, double closed) {
    final open = (1 - 0.9 * blink) * (1 - 0.85 * closed);
    _oval(canvas, 288, 587, 25, 35 * open, 4, palette.eye);
    _oval(canvas, 503, 588, 34, 38 * open, 0, palette.eye);
    if (blink < 0.4 && closed < 0.5) {
      _oval(canvas, 283, 572, 7, 8.5, 25, palette.eyeGlint);
      _oval(canvas, 492, 572, 9, 10, 30, palette.eyeGlint);
    }
  }

  void _fill(Canvas canvas, Path path, Color color) {
    canvas.drawPath(path, Paint()..color = color);
  }

  void _stroke(
    Canvas canvas,
    Path path, {
    Color? color,
    double width = _outlineWidth,
  }) {
    canvas.drawPath(
      path,
      Paint()
        ..color = color ?? palette.outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  /// An ellipse centred at (x, y), rotated [degrees] clockwise.
  void _oval(
    Canvas canvas,
    double x,
    double y,
    double radiusX,
    double radiusY,
    double degrees,
    Color color,
  ) {
    _rotated(canvas, Offset(x, y), degrees * math.pi / 180, () {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, y),
          width: radiusX * 2,
          height: radiusY * 2,
        ),
        Paint()..color = color,
      );
    });
  }

  void _rotated(Canvas canvas, Offset pivot, double radians, VoidCallback draw) {
    if (radians == 0) {
      draw();
      return;
    }
    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(radians);
    canvas.translate(-pivot.dx, -pivot.dy);
    draw();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NudiPainter oldDelegate) {
    return oldDelegate.animation != animation ||
        oldDelegate.mood != mood ||
        oldDelegate.palette != palette ||
        oldDelegate.showSpots != showSpots ||
        oldDelegate.showShadow != showShadow;
  }

  // Geometry, built once and reused every frame.
  static final Path _gillsBack = Path()
      ..moveTo(1150, 560)
      ..cubicTo(1185, 528, 1248, 522, 1248, 566)
      ..cubicTo(1250, 590, 1232, 616, 1208, 638)
      ..lineTo(1140, 600)
      ..close();

  static final Path _gillsMiddle = Path()
      ..moveTo(1080, 495)
      ..cubicTo(1108, 450, 1142, 422, 1170, 422)
      ..cubicTo(1201, 422, 1210, 450, 1203, 485)
      ..cubicTo(1195, 522, 1170, 556, 1138, 582)
      ..lineTo(1070, 545)
      ..close();

  static final Path _gillsFront = Path()
      ..moveTo(772, 450)
      ..cubicTo(790, 370, 850, 253, 912, 253)
      ..cubicTo(955, 253, 978, 330, 970, 398)
      ..cubicTo(1005, 362, 1048, 325, 1087, 325)
      ..cubicTo(1126, 327, 1130, 375, 1117, 418)
      ..cubicTo(1105, 458, 1075, 495, 1040, 522)
      ..lineTo(900, 525)
      ..close();

  static final Path _foot = Path()
      ..moveTo(231, 695)
      ..cubicTo(238, 716, 264, 726, 292, 732)
      ..cubicTo(312, 778, 400, 818, 500, 834)
      ..cubicTo(550, 843, 600, 845, 640, 844)
      ..cubicTo(760, 841, 880, 816, 990, 779)
      ..cubicTo(1050, 770, 1120, 766, 1180, 752)
      ..cubicTo(1262, 737, 1347, 716, 1348, 682)
      ..cubicTo(1348, 660, 1308, 645, 1280, 638)
      ..lineTo(1100, 640)
      ..lineTo(600, 690)
      ..close();

  static final Path _chin = Path()
      ..moveTo(231, 695)
      ..cubicTo(238, 716, 264, 726, 292, 732);

  static final Path _footCrease = Path()
      ..moveTo(1046, 742)
      ..cubicTo(1030, 756, 1010, 770, 986, 779);

  static final Path _mantle = Path()
      ..moveTo(231, 695)
      ..cubicTo(224, 682, 222, 668, 222, 654)
      ..cubicTo(222, 590, 270, 530, 315, 490)
      ..cubicTo(370, 442, 432, 421, 500, 421)
      ..cubicTo(558, 422, 610, 444, 646, 465)
      ..cubicTo(690, 445, 760, 429, 825, 429)
      ..cubicTo(930, 430, 1010, 468, 1080, 502)
      ..cubicTo(1150, 540, 1200, 578, 1245, 618)
      ..cubicTo(1265, 636, 1292, 636, 1312, 653)
      ..cubicTo(1316, 680, 1268, 715, 1220, 715)
      ..cubicTo(1175, 715, 1140, 697, 1100, 697)
      ..cubicTo(1030, 699, 940, 794, 835, 795)
      ..cubicTo(750, 795, 690, 724, 620, 724)
      ..cubicTo(560, 724, 500, 768, 430, 768)
      ..cubicTo(350, 768, 300, 704, 252, 705);

  static final Path _topLine = Path()
      ..moveTo(222, 654)
      ..cubicTo(222, 590, 270, 530, 315, 490)
      ..cubicTo(370, 442, 432, 421, 500, 421)
      ..cubicTo(558, 422, 610, 444, 646, 465)
      ..cubicTo(690, 445, 760, 429, 825, 429)
      ..cubicTo(930, 430, 1010, 468, 1080, 502)
      ..cubicTo(1150, 540, 1200, 578, 1245, 618);

  static final Path _headFold = Path()
      ..moveTo(646, 465)
      ..cubicTo(660, 475, 674, 485, 688, 494);

  static final Path _headRing = Path()
      ..moveTo(345, 420)
      ..cubicTo(300, 500, 330, 590, 400, 650)
      ..cubicTo(430, 678, 470, 690, 520, 680)
      ..lineTo(640, 520)
      ..lineTo(560, 380)
      ..close();

  static final Path _crown = Path()
      ..moveTo(392, 400)
      ..cubicTo(375, 520, 420, 640, 510, 662)
      ..cubicTo(575, 678, 660, 628, 760, 592)
      ..cubicTo(850, 558, 940, 540, 1000, 541)
      ..cubicTo(1070, 542, 1120, 610, 1200, 645)
      ..lineTo(1300, 560)
      ..lineTo(1100, 380)
      ..lineTo(600, 360)
      ..close();

  static final Path _flank = Path()
      ..moveTo(330, 535)
      ..cubicTo(285, 575, 272, 610, 273, 645)
      ..cubicTo(274, 685, 292, 696, 320, 715)
      ..lineTo(420, 790)
      ..lineTo(700, 760)
      ..lineTo(850, 815)
      ..lineTo(1100, 720)
      ..lineTo(1340, 690)
      ..lineTo(1300, 650)
      ..cubicTo(1250, 645, 1200, 610, 1100, 608)
      ..cubicTo(1010, 608, 930, 630, 850, 652)
      ..cubicTo(760, 678, 690, 695, 610, 695)
      ..cubicTo(555, 695, 540, 685, 515, 668)
      ..cubicTo(490, 655, 440, 668, 395, 640)
      ..cubicTo(355, 612, 345, 570, 330, 535)
      ..close();

  static final Path _rim = Path()
      ..moveTo(232, 695)
      ..cubicTo(250, 678, 275, 682, 300, 693)
      ..cubicTo(345, 715, 385, 738, 440, 738)
      ..cubicTo(505, 736, 555, 702, 620, 702)
      ..cubicTo(695, 702, 750, 767, 835, 768)
      ..cubicTo(925, 768, 1005, 673, 1100, 671)
      ..cubicTo(1150, 671, 1180, 690, 1220, 688)
      ..cubicTo(1260, 685, 1285, 660, 1272, 625)
      ..lineTo(1340, 645)
      ..lineTo(1330, 700)
      ..lineTo(1220, 730)
      ..lineTo(1100, 712)
      ..lineTo(960, 790)
      ..lineTo(835, 810)
      ..lineTo(720, 780)
      ..lineTo(620, 740)
      ..lineTo(430, 785)
      ..lineTo(300, 725)
      ..lineTo(235, 715)
      ..close();

  static final Path _foldShade = Path()
      ..moveTo(662, 459)
      ..cubicTo(675, 450, 695, 438, 704, 446)
      ..cubicTo(694, 455, 690, 462, 704, 476)
      ..cubicTo(714, 486, 720, 492, 721, 498)
      ..cubicTo(702, 501, 688, 495, 662, 470)
      ..close();

  static final Path _footLowShade = Path()
      ..moveTo(230, 690)
      ..cubicTo(330, 770, 400, 765, 480, 790)
      ..cubicTo(540, 815, 620, 828, 720, 860)
      ..lineTo(240, 860)
      ..close();

  static final Path _footStripe = Path()
      ..moveTo(560, 782)
      ..cubicTo(640, 762, 700, 805, 800, 795)
      ..cubicTo(900, 785, 990, 755, 1046, 730)
      ..lineTo(1010, 778)
      ..cubicTo(900, 822, 760, 842, 660, 825)
      ..cubicTo(620, 815, 590, 800, 560, 782)
      ..close();

  static final Path _footTailShade = Path()
      ..moveTo(1065, 710)
      ..cubicTo(1110, 690, 1130, 725, 1190, 722)
      ..cubicTo(1230, 722, 1250, 716, 1290, 700)
      ..lineTo(1220, 755)
      ..lineTo(970, 795)
      ..close();

  static final Path _gillShadeA = Path()
      ..moveTo(788, 448)
      ..cubicTo(800, 372, 848, 292, 874, 303)
      ..cubicTo(894, 318, 866, 362, 884, 374)
      ..cubicTo(906, 345, 940, 346, 942, 395)
      ..cubicTo(944, 420, 940, 440, 932, 465)
      ..close();

  static final Path _gillDeepA = Path()
      ..moveTo(800, 450)
      ..cubicTo(802, 405, 825, 345, 845, 352)
      ..cubicTo(865, 368, 846, 400, 858, 462)
      ..close();

  static final Path _gillGlowA = Path()
      ..moveTo(884, 270)
      ..cubicTo(905, 254, 935, 268, 950, 300)
      ..cubicTo(960, 325, 966, 355, 963, 378)
      ..cubicTo(945, 335, 918, 345, 906, 340)
      ..cubicTo(885, 325, 893, 295, 884, 270)
      ..close();

  static final Path _gillShadeB = Path()
      ..moveTo(975, 470)
      ..cubicTo(995, 420, 1048, 352, 1070, 366)
      ..cubicTo(1086, 388, 1048, 422, 1064, 430)
      ..cubicTo(1088, 398, 1104, 418, 1090, 450)
      ..cubicTo(1078, 480, 1058, 505, 1035, 522)
      ..close();

  static final Path _gillShadeC = Path()
      ..moveTo(1088, 545)
      ..cubicTo(1095, 505, 1135, 470, 1154, 482)
      ..cubicTo(1170, 498, 1142, 520, 1154, 526)
      ..cubicTo(1176, 515, 1178, 540, 1138, 582)
      ..close();

  static final Path _gillShadeD = Path()
      ..moveTo(1165, 575)
      ..cubicTo(1185, 550, 1215, 550, 1212, 572)
      ..cubicTo(1235, 570, 1232, 598, 1206, 630)
      ..close();

  static final Path _leftStalk = Path()
      ..moveTo(308, 505)
      ..cubicTo(306, 480, 300, 464, 286, 450)
      ..cubicTo(252, 420, 227, 365, 227, 320)
      ..cubicTo(227, 280, 235, 254, 258, 253)
      ..cubicTo(290, 252, 320, 302, 334, 356)
      ..cubicTo(345, 398, 340, 418, 337, 433)
      ..cubicTo(335, 449, 342, 462, 353, 475)
      ..lineTo(340, 500)
      ..lineTo(312, 515)
      ..close();

  static final Path _leftStalkLine = Path()
      ..moveTo(308, 503)
      ..cubicTo(306, 480, 300, 464, 286, 450)
      ..cubicTo(252, 420, 227, 365, 227, 320)
      ..cubicTo(227, 280, 235, 254, 258, 253)
      ..cubicTo(290, 252, 320, 302, 334, 356)
      ..cubicTo(345, 398, 340, 418, 337, 433)
      ..cubicTo(335, 449, 342, 462, 352, 475);

  static final Path _leftStalkShade = Path()
      ..moveTo(236, 306)
      ..cubicTo(255, 296, 272, 362, 288, 396)
      ..cubicTo(301, 432, 292, 452, 274, 440)
      ..cubicTo(250, 415, 233, 360, 236, 306)
      ..close();

  static final Path _rightStalk = Path()
      ..moveTo(535, 425)
      ..cubicTo(535, 405, 519, 370, 519, 320)
      ..cubicTo(519, 250, 537, 188, 576, 188)
      ..cubicTo(617, 188, 643, 260, 643, 320)
      ..cubicTo(643, 385, 608, 415, 592, 436)
      ..cubicTo(580, 452, 574, 465, 576, 478)
      ..cubicTo(580, 497, 566, 507, 550, 507)
      ..cubicTo(533, 507, 518, 494, 519, 478)
      ..cubicTo(520, 465, 536, 462, 535, 425)
      ..close();

  static final Path _rightStalkShade = Path()
      ..moveTo(546, 230)
      ..cubicTo(575, 228, 584, 285, 576, 330)
      ..cubicTo(570, 372, 548, 398, 532, 385)
      ..cubicTo(520, 340, 522, 232, 546, 230)
      ..close();
}