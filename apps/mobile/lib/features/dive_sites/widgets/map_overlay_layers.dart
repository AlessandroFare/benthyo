import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../../core/theme/app_theme.dart';
import '../services/marine_currents_service.dart';
import '../map_explore_providers.dart';

class CurrentArrowsLayer extends StatelessWidget {
  const CurrentArrowsLayer({
    super.key,
    required this.samples,
  });

  final List<MarineCurrentSample> samples;

  @override
  Widget build(BuildContext context) {
    // At ocean scale the arrows are noise; they earn their place once the
    // diver is looking at a coast.
    if (samples.isEmpty || MapCamera.of(context).zoom < 8) {
      return const SizedBox.shrink();
    }

    return MarkerLayer(
      markers: samples
          .map(
            (s) => Marker(
              point: s.point,
              width: 36,
              height: 36,
              alignment: Alignment.center,
              child: _CurrentArrow(
                velocityKmh: s.velocityKmh,
                directionDeg: s.directionDeg,
              ),
            ),
          )
          .toList(),
    );
  }
}

class _CurrentArrow extends StatelessWidget {
  const _CurrentArrow({
    required this.velocityKmh,
    required this.directionDeg,
  });

  final double velocityKmh;
  final double directionDeg;

  @override
  Widget build(BuildContext context) {
    final scale = (velocityKmh / 3.0).clamp(0.5, 1.4);
    return Transform.rotate(
      angle: directionToRadians(directionDeg),
      child: Icon(
        Icons.arrow_upward_rounded,
        size: 22 * scale,
        color: AppColors.data.withValues(alpha: 0.85),
        shadows: const [
          Shadow(
            color: AppColors.chartGround,
            blurRadius: 3,
          ),
        ],
      ),
    );
  }
}

class SpeciesHeatmapLayer extends StatelessWidget {
  const SpeciesHeatmapLayer({
    super.key,
    required this.points,
    this.maxCount,
  });

  final List<SpeciesHeatmapPoint> points;
  final int? maxCount;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();

    final peak =
        maxCount ?? points.map((p) => p.sightingCount).reduce(math.max);
    final scheme = Theme.of(context).colorScheme;

    return CircleLayer(
      circles: points
          .map(
            (p) => CircleMarker(
              point: p.location,
              radius: _radiusMeters(p.sightingCount, peak),
              color: _heatColor(scheme, p.sightingCount, peak),
              borderColor: scheme.onSurface.withValues(alpha: 0.35),
              borderStrokeWidth: 1,
              useRadiusInMeter: true,
            ),
          )
          .toList(),
    );
  }

  double _radiusMeters(int count, int peak) {
    final t = peak <= 0 ? 0.0 : (count / peak).clamp(0.0, 1.0).toDouble();
    return 800 + t * 4200;
  }

  Color _heatColor(ColorScheme scheme, int count, int peak) {
    final t = peak <= 0 ? 0.0 : (count / peak).clamp(0.0, 1.0).toDouble();
    return scheme.secondary.withValues(alpha: 0.18 + t * 0.42);
  }
}
