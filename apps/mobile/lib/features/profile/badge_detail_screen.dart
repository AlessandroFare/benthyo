import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/enums.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import 'profile_providers.dart';

class BadgeDetailScreen extends ConsumerWidget {
  const BadgeDetailScreen({super.key, required this.badgeId});

  final String badgeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final badgeAsync = ref.watch(badgeProvider(badgeId));
    final userBadgesAsync = ref.watch(userBadgesProvider);
    final languageCode = Localizations.localeOf(context).languageCode;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return AppScaffold(
      title: 'Badge',
      body: AsyncValueWidget(
        value: badgeAsync,
        data: (badge) {
          if (badge == null) {
            return const Center(child: Text('Badge not found'));
          }

          final earned = userBadgesAsync.maybeWhen(
            data: (list) =>
                list.where((ub) => ub.badgeId == badgeId).firstOrNull,
            orElse: () => null,
          );

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md).copyWith(
        bottom: BottomPadding.of(context, minimum: AppSpacing.md),
      ),
            children: [
              Center(
                child: Container(
                  width: 104,
                  height: 104,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: scheme.outline),
                  ),
                  child: badge.iconUrl != null
                      ? CachedNetworkImage(
                          imageUrl: badge.iconUrl!,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => const Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          errorWidget: (_, __, ___) => Icon(
                            Icons.military_tech_outlined,
                            size: 48,
                            color: scheme.onSurfaceVariant,
                          ),
                        )
                      : Icon(
                          Icons.military_tech_outlined,
                          size: 48,
                          color: scheme.onSurfaceVariant,
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                badge.name,
                textAlign: TextAlign.center,
                style: textTheme.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                badge.description,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: scheme.outline),
                  ),
                  child: Text(
                    'TIER ${badge.tier} · ${badge.criteriaType.label.toUpperCase()}',
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.sm + 2,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: scheme.outline),
                    bottom: BorderSide(color: scheme.outline),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      earned != null
                          ? Icons.check_circle_outline
                          : Icons.lock_outline,
                      size: 20,
                      color: earned != null
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            earned != null ? 'Earned' : 'Not yet earned',
                            style: textTheme.bodyMedium,
                          ),
                          if (earned != null)
                            Text(
                              earned.earnedAt.formattedDate(languageCode),
                              style: textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

extension _FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull {
    final iterator = this.iterator;
    if (iterator.moveNext()) return iterator.current;
    return null;
  }
}
