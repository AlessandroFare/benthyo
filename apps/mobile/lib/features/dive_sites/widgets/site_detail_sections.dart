import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/models/dive_site.dart';
import '../../../core/models/enums.dart';
import '../../../core/models/site_conditions.dart';
import '../../../core/settings/units.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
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
    final text = Theme.of(context).textTheme;
    final display = text.displayMedium?.copyWith(
      color: inkOn(context),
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.labelSmall?.copyWith(
                color: ink2On(context),
                letterSpacing: 0.8,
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
          site.metadata['depth_estimated'] == true
              ? 'MAX DEPTH (EST.)'
              : 'MAX DEPTH',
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
    final labelStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: ink2On(context),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'DEPTH',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: ink3On(context),
                    letterSpacing: 1.1,
                  ),
            ),
            const Spacer(),
            Text(
              '${estimated ? '~' : ''}${units.depthRange(depthMin, depthMax)}',
              style: labelStyle,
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
                      color: inkOn(context),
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
            Text(units.depth(0), style: labelStyle),
            const Spacer(),
            Text(units.depth(scaleM), style: labelStyle),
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
    this.showRules = true,
  });

  final SiteConditions conditions;
  final Units units;

  /// False inside a card, where the card's own edge already separates it.
  final bool showRules;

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
      decoration: showRules
          ? BoxDecoration(
              border: Border(
                top: BorderSide(color: ruleOn(context)),
                bottom: BorderSide(color: ruleOn(context)),
              ),
            )
          : null,
      padding: showRules
          ? const EdgeInsets.symmetric(vertical: 12)
          : EdgeInsets.zero,
      child: Row(
        children: [
          Expanded(
            child: _ConditionChip(icon: Icons.waves, label: currentLabel),
          ),
          Container(width: 1, height: 28, color: ruleOn(context)),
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

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'FROM THE CHART',
            style: textTheme.labelSmall?.copyWith(
              color: kickerOn(context),
              letterSpacing: 1.1,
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
                color: ink2On(context),
              ),
            ),
          ],
          if (species.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Often seen: ${species.take(4).join(' · ')}',
              style: textTheme.bodySmall?.copyWith(
                color: inkOn(context),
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
        Icon(icon, size: 14, color: ink3On(context)),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: ink2On(context),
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
        _SeaMetric(
          icon: Icons.thermostat_outlined,
          value: units.temperature(sea.seaTemperatureC!),
          label: 'Sea',
        ),
      if (sea.waveHeightM != null)
        _SeaMetric(
          icon: Icons.waves,
          value: units.waveHeight(sea.waveHeightM!),
          label: 'Waves',
        ),
      if (sea.windSpeedKmh != null)
        _SeaMetric(
          icon: Icons.air,
          value: units.speedKmh(sea.windSpeedKmh!),
          label: 'Wind',
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpacing.md),
              Expanded(child: items[i]),
            ],
          ],
        ),
        if (sea.observedAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Open-Meteo model · ${_clock(sea.observedAt!)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: ink3On(context),
                  ),
            ),
          ),
      ],
    );
  }
}

class _SeaMetric extends StatelessWidget {
  const _SeaMetric({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Icon(icon, size: 24, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  maxLines: 1,
                  style: text.displayMedium?.copyWith(
                    fontSize: 22,
                    color: inkOn(context),
                  ),
                ),
              ),
              Text(
                label,
                style: text.bodySmall?.copyWith(color: ink2On(context)),
              ),
            ],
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
        Icon(icon, size: 16, color: ink3On(context)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: inkOn(context),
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
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: cardOn(context),
        borderRadius: BorderRadius.circular(AppRadius.data),
        border: Border.all(color: AppColors.data.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Transform.rotate(
            angle: directionToRadians(live.directionDeg),
            child: Icon(
              Icons.navigation,
              color: Theme.of(context).colorScheme.primary,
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
                        style: text.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: inkOn(context),
                        ),
                      ),
                    ),
                    Text(
                      units.speedKmh(live.velocityKmh),
                      style: text.bodySmall?.copyWith(color: ink3On(context)),
                    ),
                  ],
                ),
                Text(
                  hint.detail,
                  style: text.bodySmall?.copyWith(color: ink2On(context)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
