import 'package:material_ui/material_ui.dart' hide Badge;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/life_list.dart' show Badge, UserBadge;
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ui_kit.dart';
import 'profile_providers.dart';

/// Every badge in the catalogue, earned ones marked. The profile ended on a
/// horizontal strip, which read as decoration: here the whole set is visible
/// and each badge opens its detail.
class BadgesScreen extends ConsumerWidget {
  const BadgesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogueAsync = ref.watch(badgeCatalogueProvider);
    final earnedAsync = ref.watch(userBadgesProvider);

    final earned = {
      for (final ub in earnedAsync.valueOrNull ?? const <UserBadge>[])
        ub.badgeId: ub,
    };
    final skeletonColor =
        Theme.of(context).colorScheme.surfaceContainerHighest;

    return Scaffold(
      body: AsyncValueWidget(
        value: catalogueAsync,
        onRetry: () => ref.invalidate(badgeCatalogueProvider),
        loading: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + 12,
            16,
            BottomPadding.of(context, minimum: AppSpacing.xl),
          ),
          children: [
            PageHeader(
              kicker: 'Collection',
              title: 'Badges',
              onBack: () =>
                  context.canPop() ? context.pop() : context.go('/profile'),
            ),
            const SizedBox(height: 16),
            AppSkeleton(
              enabled: true,
              child: Container(
                height: 84,
                decoration: BoxDecoration(
                  color: skeletonColor,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const SectionTitle('All badges'),
            const SizedBox(height: 10),
            for (var i = 0; i < 4; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: AppSkeleton(
                  enabled: true,
                  child: Container(
                    height: 75,
                    decoration: BoxDecoration(
                      color: skeletonColor,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                  ),
                ),
              ),
          ],
        ),
        isEmpty: (list) => list.isEmpty,
        empty: const EmptyState(
          icon: Icons.military_tech_outlined,
          title: 'No badges yet',
          subtitle: 'The badge catalogue is still being written.',
        ),
        data: (badges) {
          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + 12,
              16,
              BottomPadding.of(context, minimum: AppSpacing.xl),
            ),
            children: [
              PageHeader(
                kicker: 'Collection',
                title: 'Badges',
                onBack: () =>
                    context.canPop() ? context.pop() : context.go('/profile'),
              ).enter(context),
              const SizedBox(height: 16),
              AppCard(
                color: insetOn(context),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    AppStat(
                      value: '${earned.length}',
                      label: 'Earned',
                      size: 40,
                      color: inkOn(context),
                      labelColor: ink2On(context),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Text(
                        'of ${badges.length} badges in the catalogue. '
                        'Dive, report sightings and finish courses to unlock '
                        'them.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: ink2On(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const SectionTitle('All badges'),
              const SizedBox(height: 10),
              for (final badge in badges)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _BadgeRow(
                    badge: badge,
                    earnedAt: earned[badge.id]?.earnedAt,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _BadgeRow extends StatelessWidget {
  const _BadgeRow({required this.badge, this.earnedAt});

  final Badge badge;
  final DateTime? earnedAt;

  @override
  Widget build(BuildContext context) {
    final earned = earnedAt != null;
    return AppCard(
      onTap: () => context.push('/badges/${badge.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: earned ? insetOn(context) : groundOn(context),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: badge.iconUrl != null
                ? AppNetworkImage(
                    badge.iconUrl!,
                    cacheWidth: 150,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _glyph(context, earned),
                  )
                : _glyph(context, earned),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  badge.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: earned ? inkOn(context) : ink2On(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  badge.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: ink3On(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (earned)
            AppBadge(label: 'Earned', tone: BadgeTone.ok)
          else
            Icon(Icons.lock_outline, size: 16, color: ink3On(context)),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, size: 16, color: ink3On(context)),
        ],
      ),
    );
  }

  Widget _glyph(BuildContext context, bool earned) => Icon(
        Icons.military_tech_outlined,
        size: 24,
        color: earned
            ? Theme.of(context).colorScheme.secondary
            : ink3On(context),
      );
}
