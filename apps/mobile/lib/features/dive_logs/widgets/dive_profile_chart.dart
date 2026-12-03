import 'dart:math' as math;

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
  });

  final List<DiveProfileSample> samples;
  final Units units;

  /// Photos placed on the profile; drawn as thumbnails on the curve.
  final List<DiveProfilePin> pins;
  final ValueChanged<DiveProfilePin>? onTapPin;
  final double height;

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
        chartW = size.width - 16,
        chartH = size.height - 16;

  final Size size;
  final List<DiveProfileSample> samples;
  final double maxDepth;
  final double maxTime;
  final double pad;
  final double chartW;
  final double chartH;

  bool get isPlottable => maxDepth > 0 && maxTime > 0;

  Offset point(double timeSec, double depthM) => Offset(
        pad + (timeSec / maxTime) * chartW,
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
            image: NetworkImage(pin.url),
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
  });

  final List<DiveProfileSample> samples;
  final Color lineColor;
  final Color gridColor;
  final Color tempColor;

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
      canvas.drawLine(Offset(pad, y), Offset(pad + chartW, y), grid);
      final x = pad + chartW * i / 4;
      canvas.drawLine(Offset(x, pad), Offset(x, pad + chartH), grid);
    }

    final path = Path();
    for (var i = 0; i < sorted.length; i++) {
      final s = sorted[i];
      final point = metrics.point(s.timeSec, s.depthM);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }

    final fill = Paint()
      ..color = lineColor.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;
    final fillPath = Path.from(path)
      ..lineTo(pad + chartW, pad + chartH)
      ..lineTo(pad, pad + chartH)
      ..close();
    canvas.drawPath(fillPath, fill);

    final line = Paint()
      ..color = lineColor
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawPath(path, line);

    _paintTemperature(canvas, metrics);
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
      final x = metrics.pad + (s.timeSec / metrics.maxTime) * metrics.chartW;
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
      oldDelegate.tempColor != tempColor;
}
