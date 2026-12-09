import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';

import '../../core/models/enums.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/ui_kit.dart';
import 'profile_providers.dart';

class BadgeDetailScreen extends ConsumerWidget {
  const BadgeDetailScreen({super.key, required this.badgeId});

  final String badgeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final badgeAsync = ref.watch(badgeProvider(badgeId));
    final userBadgesAsync = ref.watch(userBadgesProvider);
    final languageCode = Localizations.localeOf(context).languageCode;
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: AsyncValueWidget(
        value: badgeAsync,
        onRetry: () => ref.invalidate(badgeProvider(badgeId)),
        data: (badge) {
          if (badge == null) {
            return EmptyState(
              icon: Icons.emoji_events_outlined,
              title: 'Badge not found',
              subtitle: 'This badge is not in your collection.',
              actionLabel: 'Go back',
              onAction: () => context.canPop() ? context.pop() : null,
            );
          }

          final earned = userBadgesAsync.maybeWhen(
            data: (list) =>
                list.where((ub) => ub.badgeId == badgeId).firstOrNull,
            orElse: () => null,
          );

          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              topInset + 12,
              16,
              BottomPadding.of(context, minimum: AppSpacing.xl),
            ),
            children: [
              Row(
                children: [
                  AppIconButton(
                    icon: Icons.arrow_back,
                    tooltip: 'Back',
                    onTap: () => context.canPop()
                        ? context.pop()
                        : context.go('/profile'),
                  ),
                  const SizedBox(width: 12),
                  Kicker('Badge', color: kickerOn(context)),
                ],
              ),
              const SizedBox(height: 28),
              Center(
                child: CircularPercentIndicator(
                  radius: 74,
                  lineWidth: 4,
                  percent: earned != null ? 1 : 0.12,
                  progressColor: AppColors.amber,
                  backgroundColor: AppColors.amber.withValues(alpha: 0.22),
                  circularStrokeCap: CircularStrokeCap.round,
                  center: Container(
                    width: 128,
                    height: 128,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: earned != null
                          ? const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFFF7C75A), AppColors.amber],
                            )
                          : null,
                      color: earned != null ? null : AppColors.water,
                    ),
                    child: badge.iconUrl != null
                        ? CachedNetworkImage(
                            imageUrl: badge.iconUrl!,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => const SizedBox.shrink(),
                            errorWidget: (_, __, ___) => const Icon(
                              Icons.emoji_events,
                              size: 56,
                              color: Color(0xFF3D2B02),
                            ),
                          )
                        : Icon(
                            Icons.emoji_events,
                            size: 56,
                            color: earned != null
                                ? const Color(0xFF3D2B02)
                                : kickerOn(context),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                badge.name,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Barlow Condensed',
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  height: 1.05,
                  color: inkOn(context),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: AppBadge(
                  label: 'Tier ${badge.tier} · ${badge.criteriaType.label}',
                  tone: BadgeTone.neutral,
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: earned != null
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.okBg,
                          borderRadius: BorderRadius.circular(AppRadius.field),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle,
                              size: 18,
                              color: okOn(context),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Earned · ${earned.earnedAt.formattedDate(languageCode)}',
                              style: TextStyle(
                                fontFamily: 'Barlow',
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: okOn(context),
                              ),
                            ),
                          ],
                        ),
                      )
                    : const AppBadge(
                        label: 'Not yet earned',
                        tone: BadgeTone.neutral,
                        icon: Icons.lock_outline,
                      ),
              ),
              const SizedBox(height: 24),
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Text(
                  badge.description,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 14,
                    height: 1.5,
                    color: ink2On(context),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              AppGhostButton(
                label: 'All badges',
                icon: Icons.workspace_premium_outlined,
                onTap: () =>
                    context.canPop() ? context.pop() : context.go('/profile'),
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
