import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/settings/units.dart';
import '../../../core/theme/app_theme.dart';

class DiveProfileSample {
  const DiveProfileSample({
    required this.timeSec,
    required this.depthM,
    this.tempC,
  });

  final double timeSec;
  final double depthM;

  /// Water temperature at this sample, when the computer recorded it. Dive
  /// computers log it on the same timeline as depth (ScubaSpot draws both).
  final double? tempC;

  factory DiveProfileSample.fromJson(Map<String, dynamic> json) =>
      DiveProfileSample(
        timeSec: (json['t_sec'] as num?)?.toDouble() ??
            (json['timeSec'] as num?)?.toDouble() ??
            0,
        depthM: (json['depth_m'] as num?)?.toDouble() ??
            (json['depthM'] as num?)?.toDouble() ??
            0,
        tempC: (json['temp_c'] as num?)?.toDouble() ??
            (json['tempC'] as num?)?.toDouble(),
      );
}

/// A photo the diver has placed at a moment on the profile.
class DiveProfilePin {
  const DiveProfilePin({required this.timeSec, required this.url});

  final double timeSec;
  final String url;
}

class DiveProfileChart extends StatelessWidget {
  const DiveProfileChart({
    super.key,
    required this.samples,
    required this.units,
    this.pins = const [],
    this.onTapPin,
    this.height = 160,
    this.showHeader = true,
  });

  final List<DiveProfileSample> samples;
  final Units units;

  /// Photos placed on the profile; drawn as thumbnails on the curve.
  final List<DiveProfilePin> pins;
  final ValueChanged<DiveProfilePin>? onTapPin;
  final double height;

  /// Off when the caller supplies its own card header around the plot.
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    if (samples.length < 2) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    // CustomPaint is invisible to assistive technology. Summarize the
    // profile numerically so TalkBack/VoiceOver can announce it.
    final sorted = [...samples]
      ..sort((a, b) => a.timeSec.compareTo(b.timeSec));
    final maxDepth = sorted.map((s) => s.depthM).reduce(math.max);
    final maxTimeSec = sorted.map((s) => s.timeSec).reduce(math.max);
    final avgDepth = sorted.map((s) => s.depthM).reduce((a, b) => a + b) /
        sorted.length;
    final temps = sorted
        .map((s) => s.tempC)
        .whereType<double>()
        .toList();
    final hasTemp = temps.length >= 2;
    final tempSummary = hasTemp
        ? ' Water temperature ${units.temperature(temps.reduce(math.min))} to '
            '${units.temperature(temps.reduce(math.max))}.'
        : '';
    final pinSummary = pins.isEmpty
        ? ''
        : ' ${pins.length} photo${pins.length == 1 ? '' : 's'} placed on it.';
    final profileSummary = 'Dive profile chart. '
        'Maximum depth ${units.depth(maxDepth)}, '
        'average depth ${units.depth(avgDepth)}, '
        'duration ${(maxTimeSec / 60).toStringAsFixed(1)} minutes.'
        '$tempSummary$pinSummary';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader) ...[
          Row(
            children: [
              Text(
                'DIVE PROFILE',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      letterSpacing: 1.2,
                    ),
              ),
              const Spacer(),
              if (hasTemp)
                _LegendChip(
                  color: AppColors.signal,
                  label: units.isMetric ? 'TEMP °C' : 'TEMP °F',
                ),
              if (hasTemp) const SizedBox(width: AppSpacing.sm),
              _LegendChip(
                color: scheme.primary,
                label: units.isMetric ? 'DEPTH M' : 'DEPTH FT',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        Semantics(
          label: profileSummary,
          textDirection: TextDirection.ltr,
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final metrics = _ChartMetrics(
                  size: constraints.biggest,
                  samples: sorted,
                  maxDepth: maxDepth,
                  maxTime: maxTimeSec,
                );
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _ProfilePainter(
                          samples: samples,
                          lineColor: scheme.primary,
                          gridColor: scheme.outline,
                          tempColor: AppColors.signal,
                          units: units,
                        ),
                      ),
                    ),
                    for (final pin in pins)
                      if (metrics.pinOffset(pin) case final point?)
                        Positioned(
                          left: (point.dx - _pinRadius).clamp(
                            0.0,
                            math.max(0.0, constraints.maxWidth - _pinRadius * 2),
                          ),
                          top: (point.dy - _pinRadius).clamp(
                            0.0,
                            math.max(
                              0.0,
                              constraints.maxHeight - _pinRadius * 2,
                            ),
                          ),
                          child: _ProfilePinTile(
                            pin: pin,
                            onTap: onTapPin == null
                                ? null
                                : () => onTapPin!(pin),
                          ),
                        ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

const double _pinRadius = 15;

/// Depth on the drawn curve at an arbitrary time, linearly between the two
/// samples that bracket it, so a pin lands on the line and not beside it.
double profileDepthAt(List<DiveProfileSample> samples, double timeSec) {
  if (samples.isEmpty) return 0;
  if (timeSec <= samples.first.timeSec) return samples.first.depthM;
  if (timeSec >= samples.last.timeSec) return samples.last.depthM;
  for (var i = 1; i < samples.length; i++) {
    final a = samples[i - 1];
    final b = samples[i];
    if (timeSec <= b.timeSec) {
      final span = b.timeSec - a.timeSec;
      if (span <= 0) return b.depthM;
      return a.depthM +
          (b.depthM - a.depthM) * ((timeSec - a.timeSec) / span);
    }
  }
  return samples.last.depthM;
}

/// The chart's plot box: shared by the curve painter and the pin placement so
/// a photo sits exactly on the line.
class _ChartMetrics {
  _ChartMetrics({
    required this.size,
    required this.samples,
    required this.maxDepth,
    required this.maxTime,
  })  : pad = 8,
        leftPad = 34,
        chartW = math.max(0, size.width - 42),
        chartH = math.max(0, size.height - 16);

  final Size size;
  final List<DiveProfileSample> samples;
  final double maxDepth;
  final double maxTime;
  final double pad;

  /// Room on the left for the depth labels of the axis.
  final double leftPad;
  final double chartW;
  final double chartH;

  bool get isPlottable => maxDepth > 0 && maxTime > 0;

  Offset point(double timeSec, double depthM) => Offset(
        leftPad + (timeSec / maxTime) * chartW,
        pad + (depthM / maxDepth) * chartH,
      );

  /// Depth at an arbitrary time, so a pin lands on the drawn curve.
  double depthAt(double t) => profileDepthAt(samples, t);

  Offset? pinOffset(DiveProfilePin pin) {
    if (!isPlottable || pin.timeSec < 0 || pin.timeSec > maxTime) return null;
    return point(pin.timeSec, depthAt(pin.timeSec));
  }
}

class _ProfilePinTile extends StatelessWidget {
  const _ProfilePinTile({required this.pin, this.onTap});

  final DiveProfilePin pin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: _pinRadius * 2,
        height: _pinRadius * 2,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.signal,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          image: DecorationImage(
            image: CachedNetworkImageProvider(pin.url),
            fit: BoxFit.cover,
          ),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 14, height: 2, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: ink3On(context),
                letterSpacing: 0.8,
              ),
        ),
      ],
    );
  }
}

class _ProfilePainter extends CustomPainter {
  _ProfilePainter({
    required this.samples,
    required this.lineColor,
    required this.gridColor,
    required this.tempColor,
    required this.units,
  });

  final List<DiveProfileSample> samples;
  final Color lineColor;
  final Color gridColor;
  final Color tempColor;
  final Units units;

  @override
  void paint(Canvas canvas, Size size) {
    final sorted = [...samples]..sort((a, b) => a.timeSec.compareTo(b.timeSec));
    final maxDepth = sorted.map((s) => s.depthM).reduce(math.max);
    final maxTime = sorted.map((s) => s.timeSec).reduce(math.max);
    final metrics = _ChartMetrics(
      size: size,
      samples: sorted,
      maxDepth: maxDepth,
      maxTime: maxTime,
    );
    if (!metrics.isPlottable) return;

    final pad = metrics.pad;
    final chartW = metrics.chartW;
    final chartH = metrics.chartH;

    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    for (var i = 0; i <= 4; i++) {
      final y = pad + chartH * i / 4;
      canvas.drawLine(
        Offset(metrics.leftPad, y),
        Offset(metrics.leftPad + chartW, y),
        grid,
      );
      final x = metrics.leftPad + chartW * i / 4;
      canvas.drawLine(Offset(x, pad), Offset(x, pad + chartH), grid);
      // The scale, not just the shape: 0 at the surface, max at the floor.
      _paintText(
        canvas,
        units.depth(maxDepth * i / 4),
        Offset(0, y - 5.5),
        TextStyle(
          fontFamily: monoFont,
          fontSize: 9,
          fontWeight: FontWeight.w500,
          color: gridColor,
        ),
        maxWidth: metrics.leftPad - 6,
      );
    }

    final path = _smoothPath(metrics, sorted);

    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.20),
          lineColor.withValues(alpha: 0.02),
        ],
      ).createShader(
        Rect.fromLTWH(metrics.leftPad, pad, chartW, chartH),
      )
      ..style = PaintingStyle.fill;
    final fillPath = Path.from(path)
      ..lineTo(metrics.leftPad + chartW, pad + chartH)
      ..lineTo(metrics.leftPad, pad + chartH)
      ..close();
    canvas.drawPath(fillPath, fill);

    // Average depth: a dashed guide with its value, so the curve has a
    // reference to read against.
    final avgDepth =
        sorted.map((s) => s.depthM).reduce((a, b) => a + b) / sorted.length;
    final avgY = metrics.point(0, avgDepth).dy;
    final dash = Paint()
      ..color = lineColor.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (var x = metrics.leftPad; x < metrics.leftPad + chartW; x += 10) {
      canvas.drawLine(
        Offset(x, avgY),
        Offset(math.min(x + 6, metrics.leftPad + chartW), avgY),
        dash,
      );
    }
    _paintText(
      canvas,
      'AVG ${units.depth(avgDepth)}',
      Offset(metrics.leftPad + 4, avgY - 11),
      TextStyle(
        fontFamily: monoFont,
        fontSize: 8.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: lineColor.withValues(alpha: 0.8),
      ),
    );

    final line = Paint()
      ..color = lineColor
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, line);

    _paintTemperature(canvas, metrics);
  }

  /// Catmull-Rom through the sample points: a dive profile is a continuous
  /// curve, and the straight segments read as a polygon at small sizes.
  Path _smoothPath(_ChartMetrics metrics, List<DiveProfileSample> sorted) {
    final pts = [
      for (final s in sorted) metrics.point(s.timeSec, s.depthM),
    ];
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = i == 0 ? pts[i] : pts[i - 1];
      final p1 = pts[i];
      final p2 = pts[i + 1];
      final p3 = i + 2 < pts.length ? pts[i + 2] : p2;
      final c1 = Offset(
        p1.dx + (p2.dx - p0.dx) / 6,
        p1.dy + (p2.dy - p0.dy) / 6,
      );
      final c2 = Offset(
        p2.dx - (p3.dx - p1.dx) / 6,
        p2.dy - (p3.dy - p1.dy) / 6,
      );
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path;
  }

  void _paintText(
    Canvas canvas,
    String text,
    Offset at,
    TextStyle style, {
    double? maxWidth,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth ?? double.infinity);
    painter.paint(canvas, at);
  }

  /// Temperature shares the time axis but has its own vertical scale, so it
  /// reads as a second series rather than a second depth curve.
  void _paintTemperature(Canvas canvas, _ChartMetrics metrics) {
    final temps = metrics.samples.where((s) => s.tempC != null).toList();
    if (temps.length < 2) return;

    var minT = temps.first.tempC!;
    var maxT = temps.first.tempC!;
    for (final s in temps) {
      minT = math.min(minT, s.tempC!);
      maxT = math.max(maxT, s.tempC!);
    }
    final span = (maxT - minT) < 0.5 ? 0.5 : (maxT - minT);

    final path = Path();
    for (var i = 0; i < temps.length; i++) {
      final s = temps[i];
      final x = metrics.leftPad + (s.timeSec / metrics.maxTime) * metrics.chartW;
      // Warm at the top of the band, cold at the bottom.
      final y = metrics.pad +
          (1 - (s.tempC! - minT) / span) * metrics.chartH;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final tempLine = Paint()
      ..color = tempColor
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, tempLine);
  }

  @override
  bool shouldRepaint(covariant _ProfilePainter oldDelegate) =>
      oldDelegate.samples != samples ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.gridColor != gridColor ||
      oldDelegate.tempColor != tempColor ||
      oldDelegate.units != units;
}
