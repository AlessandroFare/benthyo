import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/models/dive_site.dart';
import '../../../core/models/enums.dart';
import '../../../core/models/site_conditions.dart';
import '../../../core/settings/units.dart';
import '../../../core/theme/app_theme.dart';
import '../services/marine_currents_service.dart';

/// Shared building blocks for the dive-site detail page and the map preview
/// sheet. Kept in one place so both screens show the same numbers instead of
/// two copies drifting apart.

// ── Site soundings (headline numbers) ──────────────────────────────────────

class SiteStatsRow extends StatelessWidget {
  const SiteStatsRow({super.key, required this.site, required this.units});

  final DiveSite site;
  final Units units;

  @override
  Widget build(BuildContext context) {
    final display = Theme.of(context).textTheme.displayMedium?.copyWith(
          color: AppColors.chartInk,
          height: 0.9,
        );

    Widget stat(String value, String label) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: display),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
                color: AppColors.chartInk3,
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // The ETL fills a default 0-30 m band when the source carries no depth;
        // `depth_estimated` marks those rows so the number is never read as fact.
        stat(
          '${site.metadata['depth_estimated'] == true ? '~' : ''}${units.depth(site.depthMax)}',
          site.metadata['depth_estimated'] == true ? 'MAX DEPTH (EST.)' : 'MAX DEPTH',
        ),
        // depthMin 0 means the source never reported an entry depth.
        if (site.depthMin > 0) ...[
          const SizedBox(width: AppSpacing.md),
          stat(
            '${site.metadata['depth_estimated'] == true ? '~' : ''}${units.depth(site.depthMin)}',
            'MIN DEPTH',
          ),
        ],
        const SizedBox(width: AppSpacing.md),
        stat(site.difficulty.label, 'LEVEL'),
      ],
    );
  }
}

// ── Depth ruler ────────────────────────────────────────────────────────────

class SiteDepthRuler extends StatelessWidget {
  const SiteDepthRuler({
    super.key,
    required this.depthMin,
    required this.depthMax,
    required this.units,
    this.estimated = false,
  });

  final double depthMin;
  final double depthMax;
  final Units units;
  final bool estimated;

  @override
  Widget build(BuildContext context) {
    // A 60 m ruler, extended in 20 m steps for deeper technical sites.
    final scaleM = math.max(60.0, (depthMax / 20).ceil() * 20.0);
    final fraction = (depthMax / scaleM).clamp(0.0, 1.0);
    final rulerStyle = TextStyle(
      fontSize: 11,
      color: AppColors.chartInk3.withValues(alpha: 0.9),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'DEPTH',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
                color: AppColors.chartInk3,
              ),
            ),
            const Spacer(),
            Text(
              '${estimated ? '~' : ''}${units.depthRange(depthMin, depthMax)}',
              style: const TextStyle(fontSize: 13, color: AppColors.chartInk2),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            return SizedBox(
              height: 12,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: AppColors.depthScale,
                        ),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                    ),
                  ),
                  Positioned(
                    left: (constraints.maxWidth - 2) * fraction,
                    top: -2,
                    child: Container(
                      width: 2,
                      height: 16,
                      color: AppColors.chartInk,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Text(units.depth(0), style: rulerStyle),
            const Spacer(),
            Text(units.depth(scaleM), style: rulerStyle),
          ],
        ),
      ],
    );
  }
}

// ── Logged conditions row ──────────────────────────────────────────────────

class SiteConditionsRow extends StatelessWidget {
  const SiteConditionsRow({
    super.key,
    required this.conditions,
    required this.units,
  });

  final SiteConditions conditions;
  final Units units;

  @override
  Widget build(BuildContext context) {
    final visibility = conditions.avgVisibilityM;
    final currentLabel = conditions.currentLabel();
    final logCount = conditions.logCount;
    final visibilityLabel = visibility != null
        ? '${units.depth(visibility)} vis'
        : logCount > 0
            ? '$logCount diver logs'
            : 'No logs yet';

    return Container(
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.chartRule),
          bottom: BorderSide(color: AppColors.chartRule),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: _ConditionChip(
              icon: Icons.waves,
              label: currentLabel,
            ),
          ),
          Container(width: 1, height: 28, color: AppColors.chartRule),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: _ConditionChip(
                icon: Icons.visibility_outlined,
                label: visibilityLabel,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Chart facts ────────────────────────────────────────────────────────────

class SiteChartFacts extends StatelessWidget {
  const SiteChartFacts({super.key, required this.site});

  final DiveSite site;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final travelRaw = site.metadata['travel_time_minutes'];
    final depthHint = site.metadata['depth_hint'] as String?;
    final precision = site.metadata['coords_precision'] as String?;
    final rawSpecies = site.metadata['notable_species'];
    final species = rawSpecies is List
        ? rawSpecies
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty)
            .toList()
        : const <String>[];

    String? travel;
    if (travelRaw is num) {
      final minutes = travelRaw.round();
      travel = minutes >= 60
          ? '${(minutes / 60).toStringAsFixed(1)} h travel'
          : '$minutes min travel';
    }

    final hasAnything = travel != null ||
        (depthHint != null && depthHint.trim().isNotEmpty) ||
        species.isNotEmpty ||
        precision != null;
    if (!hasAnything) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.chartInset,
        border: Border.all(color: AppColors.chartRule),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'FROM THE CHART',
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.data,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              if (travel != null)
                _MetaLabel(
                  icon: Icons.directions_boat_outlined,
                  label: travel,
                ),
              if (precision != null)
                _MetaLabel(
                  icon: precision == 'geocoded'
                      ? Icons.verified_outlined
                      : Icons.help_outline,
                  label: precision == 'geocoded'
                      ? 'Coordinates verified'
                      : 'Coordinates approximate',
                ),
            ],
          ),
          if (depthHint != null && depthHint.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              depthHint,
              style: textTheme.bodySmall?.copyWith(
                height: 1.4,
                color: AppColors.chartInk2,
              ),
            ),
          ],
          if (species.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Often seen: ${species.take(4).join(' · ')}',
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.chartInk,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MetaLabel extends StatelessWidget {
  const _MetaLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.chartInk3),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.chartInk2,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

// ── Today's sea state ──────────────────────────────────────────────────────

class SiteSeaStateRow extends StatelessWidget {
  const SiteSeaStateRow({super.key, required this.sea, required this.units});

  final SeaConditions sea;
  final Units units;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      if (sea.seaTemperatureC != null)
        _ConditionChip(
          icon: Icons.thermostat_outlined,
          label: '${units.temperature(sea.seaTemperatureC!)} sea',
        ),
      if (sea.waveHeightM != null)
        _ConditionChip(
          icon: Icons.waves,
          label: '${units.waveHeight(sea.waveHeightM!)} waves',
        ),
      if (sea.windSpeedKmh != null)
        _ConditionChip(
          icon: Icons.air,
          label: '${units.speedKmh(sea.windSpeedKmh!)} wind',
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 16, runSpacing: 6, children: items),
        if (sea.observedAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Open-Meteo model · ${_clock(sea.observedAt!)}',
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.chartInk3,
              ),
            ),
          ),
      ],
    );
  }
}

String _clock(DateTime time) {
  final local = time.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

class _ConditionChip extends StatelessWidget {
  const _ConditionChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.chartInk3),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.chartInk,
                ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

// ── Live drift hint ────────────────────────────────────────────────────────

class SiteDriftHintCard extends StatelessWidget {
  const SiteDriftHintCard({
    super.key,
    required this.hint,
    required this.live,
    required this.units,
  });

  final DriftPlanHint hint;
  final MarineCurrentSample live;
  final Units units;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.chartInset,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.data.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Transform.rotate(
            angle: directionToRadians(live.directionDeg),
            child: const Icon(
              Icons.navigation,
              color: AppColors.data,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        hint.label,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.chartInk,
                        ),
                      ),
                    ),
                    Text(
                      units.speedKmh(live.velocityKmh),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.chartInk3,
                      ),
                    ),
                  ],
                ),
                Text(
                  hint.detail,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.chartInk2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
