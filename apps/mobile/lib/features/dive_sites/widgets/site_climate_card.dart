import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/site_climate.dart';
import '../../../core/settings/units.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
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
    final text = Theme.of(context).textTheme;
    final now = DateTime.now().month;
    final headline = climate.forMonth(now) ?? climate.warmest!;
    final warmest = climate.warmest!;
    final coldest = climate.coldest!;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  'SEA TEMPERATURE',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelSmall?.copyWith(
                    color: kickerOn(context),
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              Text(
                units.temperature(headline.meanSstC),
                style: text.displayMedium?.copyWith(
                  fontSize: 22,
                  color: inkOn(context),
                ),
              ),
              const SizedBox(width: 4),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  SiteClimate.monthName(headline.month).substring(0, 3),
                  style: text.bodySmall?.copyWith(color: ink2On(context)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ClimateBars(climate: climate, currentMonth: now),
          const SizedBox(height: 8),
          Text(
            'Yearly ${units.temperature(coldest.meanSstC)} to '
            '${units.temperature(warmest.meanSstC)}',
            style: text.bodySmall?.copyWith(color: ink2On(context)),
          ),
          const SizedBox(height: 2),
          Text(
            'Monthly average 2003–2014 · NOAA MUR. Model, not a measurement.',
            style: text.bodySmall?.copyWith(color: ink3On(context)),
          ),
        ],
      ),
    );
  }
}

/// Twelve columns, the current month in deep teal. Bars are normalised over
/// the site's own range so a tropical site still reads as a wave.
class _ClimateBars extends StatelessWidget {
  const _ClimateBars({required this.climate, required this.currentMonth});

  final SiteClimate climate;
  final int currentMonth;

  @override
  Widget build(BuildContext context) {
    final values = climate.months.map((m) => m.meanSstC).toList();
    final low = values.reduce((a, b) => a < b ? a : b) - 2;
    final high = values.reduce((a, b) => a > b ? a : b);
    final span = (high - low).clamp(1.0, 40.0);

    return SizedBox(
      height: 64,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final month in climate.months) ...[
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    height: 4 + 30 * ((month.meanSstC - low) / span),
                    decoration: BoxDecoration(
                      color: month.month == currentMonth
                          ? AppColors.deep
                          : AppColors.mint,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    SiteClimate.monthName(month.month).substring(0, 1),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: ink3On(context),
                          fontWeight: month.month == currentMonth
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 3),
          ],
        ],
      ),
    );
  }
}
