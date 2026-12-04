import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/seasonal_forecast.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/num_x.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../discovery_providers.dart';

class SeasonalForecastCard extends ConsumerWidget {
  const SeasonalForecastCard({
    super.key,
    required this.speciesId,
    this.siteId,
    this.title = 'Best season to see',
  });

  final String speciesId;
  final String? siteId;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final forecastAsync = ref.watch(
      speciesSeasonalForecastProvider((speciesId: speciesId, siteId: siteId)),
    );
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: AsyncValueWidget(
          value: forecastAsync,
          data: (forecast) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(
                forecast.bestSeasonLabel(),
                style: textTheme.headlineSmall?.copyWith(
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Based on ${forecast.totalSightings.humanizedCount()} community '
                '${forecast.totalSightings == 1 ? 'sighting' : 'sightings'}',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (forecast.monthlyCounts.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                _MonthBars(counts: forecast.monthlyCounts),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthBars extends StatelessWidget {
  const _MonthBars({required this.counts});

  final Map<int, int> counts;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final peak = counts.values.fold<int>(0, (a, b) => a > b ? a : b);
    // Bars in a fixed-height box, month labels in their own row: a label's
    // line height must never push the bars out of the box.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 56,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(12, (index) {
              final value = counts[index + 1] ?? 0;
              final height = peak == 0 ? 4.0 : (value / peak) * 56;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Container(
                    height: height < 4 ? 4 : height,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: List.generate(
            12,
            (index) => Expanded(
              child: Text(
                SeasonalForecast.monthNames[index + 1],
                textAlign: TextAlign.center,
                maxLines: 1,
                style: textTheme.labelSmall,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
