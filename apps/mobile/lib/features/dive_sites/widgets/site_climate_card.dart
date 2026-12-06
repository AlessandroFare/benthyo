import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/site_climate.dart';
import '../../../core/settings/units.dart';
import '../../../core/theme/app_theme.dart';
import '../dive_sites_providers.dart';

/// Seasonal sea temperature for a site, from a public climatology.
///
/// Shown only when the ETL has filled `site_climate` for this site, and always
/// labelled as a model average: it is not what a diver measured that day.
class SiteClimateCard extends ConsumerWidget {
  const SiteClimateCard({super.key, required this.siteId});

  final String siteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final climate = ref.watch(siteClimateProvider(siteId)).valueOrNull;
    if (climate == null || climate.isEmpty) return const SizedBox.shrink();

    final units = ref.watch(unitsProvider);
    final textTheme = Theme.of(context).textTheme;
    final headline =
        climate.forMonth(DateTime.now().month) ?? climate.warmest!;
    final warmest = climate.warmest!;
    final coldest = climate.coldest!;

    return Padding(
      // Carries its own gap: when there is no climate the widget disappears
      // without leaving a hole in the list above it.
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Container(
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
              'SEA TEMPERATURE',
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.data,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  units.temperature(headline.meanSstC),
                  style: textTheme.headlineMedium?.copyWith(
                    color: AppColors.chartInk,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  SiteClimate.monthName(headline.month),
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.chartInk2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Yearly ${units.temperature(coldest.meanSstC)} to '
              '${units.temperature(warmest.meanSstC)}',
              style: textTheme.bodySmall?.copyWith(color: AppColors.chartInk2),
            ),
            const SizedBox(height: 6),
            Text(
              'Monthly average 2003–2014 · NOAA MUR. Model, not a measurement.',
              style: textTheme.bodySmall?.copyWith(color: AppColors.chartInk3),
            ),
          ],
        ),
      ),
    );
  }
}
