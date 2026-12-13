import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A header that ends in water: three slow wave layers so the page below reads
/// as the sea the header sits on. The motion is a 12 s drift, not a loop you
/// watch; reduced-motion settles it and sunlight drops to flat fills.
class WaveHeader extends StatelessWidget {
  const WaveHeader({
    super.key,
    required this.child,
    this.deep = true,
    this.gradient,
    this.backgroundColor,
    this.frontColor,
    this.waveHeight = 44,
    this.padding,
    this.image,
    this.imageCredit,
  });

  final Widget child;

  /// Deep water: white text on the teal gradient. False keeps ink on the pale
  /// surface gradient.
  final bool deep;

  /// Overrides the palette gradient. Content still uses [deep] for its ink.
  final Gradient? gradient;
  final Color? backgroundColor;

  /// The page colour under the waves. Defaults to the resolved ground.
  final Color? frontColor;
  final double waveHeight;
  final EdgeInsetsGeometry? padding;

  /// Photograph behind the content, covered and scrimmed so the deep ink
  /// stays readable. Replaces the wash gradient; [deep] still picks ink.
  final ImageProvider? image;

  /// Tiny credit over the photo, bottom-right above the waves (licences
  /// that require attribution).
  final String? imageCredit;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final sunlight = Theme.of(context).brightness == Brightness.light &&
        MediaQuery.maybeHighContrastOf(context) == true;
    final front = frontColor ?? groundOn(context);
    final base = backgroundColor ?? (deep ? AppColors.navy : AppColors.seaMid);
    final wash = gradient ??
        (deep ? AppColors.deepHeaderGradient : AppColors.seaHeaderGradient);

    // Sunlight is a flat theme: solid bands, so nothing depends on a blend.
    final back = sunlight
        ? (deep ? AppColors.mint : AppColors.seaMid)
        : (deep
            ? AppColors.mint.withValues(alpha: 0.38)
            : Colors.white.withValues(alpha: 0.55));
    final mid = sunlight
        ? (deep ? AppColors.seaGlow : AppColors.mint)
        : (deep
            ? AppColors.seaGlow.withValues(alpha: 0.32)
            : AppColors.mint.withValues(alpha: 0.55));

    // Photo heroes: a navy scrim deepening toward the base keeps the white
    // ink readable on the brightest water; dark/sunlight themes go heavier.
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scrim = image == null
        ? null
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, 0.38, 1],
            colors: [
              AppColors.abyss.withValues(
                alpha: sunlight ? 0.72 : (dark ? 0.66 : 0.60),
              ),
              AppColors.abyss.withValues(
                alpha: sunlight ? 0.93 : (dark ? 0.90 : 0.88),
              ),
              AppColors.abyss.withValues(
                alpha: sunlight ? 0.98 : (dark ? 0.96 : 0.94),
              ),
            ],
          );

    final padded = Padding(
      padding: padding ??
          EdgeInsets.fromLTRB(20, 14, 20, waveHeight + AppSpacing.md),
      child: child,
    );

    return Stack(
      children: [
        // BoxDecoration paints its image over its gradient, so a photo's
        // scrim must be its own layer above the image, not the gradient slot.
        if (image == null)
          Container(
            width: double.infinity,
            decoration: BoxDecoration(color: base, gradient: wash),
            child: padded,
          )
        else
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: base,
              image: DecorationImage(
                image: image!,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: scrim),
              child: padded,
            ),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: waveHeight,
          child: IgnorePointer(
            child: WaveBand(
              colors: [back, mid, front],
              animate: !reduce && !sunlight,
            ),
          ),
        ),
        if (imageCredit != null)
          Positioned(
            right: 16,
            bottom: waveHeight + 6,
            child: Text(
              imageCredit!,
              style: TextStyle(
                fontSize: 9,
                color: Colors.white.withValues(alpha: 0.55),
              ),
            ),
          ),
      ],
    );
  }
}

/// Three drifting wave layers filling a strip from its bottom edge. Standalone
/// so a hero photo can end on the same water as a [WaveHeader].
class WaveBand extends StatefulWidget {
  const WaveBand({
    super.key,
    required this.colors,
    this.animate = true,
  });

  /// Back, middle, front. The front layer should be the page colour.
  final List<Color> colors;
  final bool animate;

  @override
  State<WaveBand> createState() => _WaveBandState();
}

class _WaveBandState extends State<WaveBand>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant WaveBand oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final painter = _WavePainter(colors: widget.colors);
    if (!widget.animate) {
      return CustomPaint(painter: painter, size: Size.infinite);
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) => CustomPaint(
        painter: _WavePainter(
          colors: widget.colors,
          phase: _controller.value,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  const _WavePainter({required this.colors, this.phase = 0});

  final List<Color> colors;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    // Back to front: each layer fills to the bottom, so only the band above
    // the next curve stays visible.
    final layers = [
      (color: colors[0], baseline: 0.46, amp: 0.26, period: 1.25, drift: 1.0),
      if (colors.length > 2)
        (
          color: colors[1],
          baseline: 0.64,
          amp: 0.22,
          period: 0.92,
          drift: -1.4
        ),
      (color: colors.last, baseline: 0.78, amp: 0.18, period: 1.5, drift: 0.7),
    ];

    for (final layer in layers) {
      final path = Path()..moveTo(0, size.height);
      final period = size.width * layer.period;
      final shift = phase * 2 * math.pi * layer.drift;
      // One sample every 6 px is smooth at this amplitude and cheap on a
      // 60 fps header.
      const step = 6.0;
      for (double x = 0; x <= size.width + step; x += step) {
        final y = size.height * layer.baseline +
            size.height *
                layer.amp *
                math.sin(x / period * 2 * math.pi + shift);
        path.lineTo(x, y);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = layer.color);
    }
  }

  @override
  bool shouldRepaint(covariant _WavePainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.colors != colors;
}
