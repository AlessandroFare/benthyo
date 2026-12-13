import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/ui_kit.dart';
import 'notifications_providers.dart';

/// The diver's inbox: likes, comments, replies, mentions, new followers and
/// highlights from people they follow. Rows are written by the database, so
/// this screen only reads them and marks them read.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listAsync = ref.watch(notificationsProvider);
    final unread = ref.watch(unreadNotificationsProvider);
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: AsyncValueWidget(
        value: listAsync,
        onRetry: () => ref.invalidate(notificationsProvider),
        isEmpty: (items) => items.isEmpty,
        empty: const EmptyState(
          icon: Icons.notifications_none,
          title: 'Nothing yet',
          subtitle:
              'Likes, comments, mentions and new followers will land here.',
        ),
        data: (items) {
          // Same day buckets as the mockup: Today, Yesterday, then the week.
          final groups = <String, List<AppNotification>>{};
          for (final item in items) {
            groups.putIfAbsent(_dayLabel(item.createdAt), () => []).add(item);
          }

          var order = 0;
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(notificationsProvider),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                topInset + 12,
                16,
                BottomPadding.of(context, minimum: AppSpacing.xl),
              ),
              children: [
                PageHeader(
                  kicker: 'Inbox',
                  title: 'Notifications',
                  onBack: () =>
                      context.canPop() ? context.pop() : context.go('/map'),
                  actions: [
                    if (unread > 0)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => ref
                            .read(notificationsRepositoryProvider)
                            .markAllRead(),
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'Mark all as read',
                            style: TextStyle(
                              fontFamily: 'Barlow',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: kickerOn(context),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                for (final entry in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 20, 2, 9),
                    child: SectionTitle(entry.key, color: ink2On(context)),
                  ),
                  for (final item in entry.value)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: _NotificationTile(item: item)
                          .enter(context, order: order++),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The bell and its unread count, for a screen's app bar.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationsProvider);
    return IconButton(
      tooltip: 'Notifications',
      onPressed: () => context.push('/notifications'),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 9 ? '9+' : '$unread'),
        child: const Icon(Icons.notifications_none),
      ),
    );
  }
}

class _NotificationTile extends ConsumerWidget {
  const _NotificationTile({required this.item});

  final AppNotification item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open() {
      ref.read(notificationsRepositoryProvider).markRead(item.id);
      if (item.type == 'review') {
        // A site decision has a screen to land on; a claim decision is read
        // here and acted on from the centre page.
        if (item.subjectKind == 'site') context.push('/suggest-site');
      } else if (item.type == 'reminder' || item.type == 'weather_warning') {
        context.push('/bookings');
      } else if (item.postId != null) {
        context.push('/feed/post/${item.postId}');
      } else if (item.actorUsername?.isNotEmpty == true) {
        context.push('/u/${item.actorUsername}');
      }
    }

    final tint = _tint(context, item.type);
    final avatar = item.actorAvatarUrl;

    return Opacity(
      opacity: item.isUnread ? 1 : 0.82,
      child: AppCard(
        padding: const EdgeInsets.all(12),
        radius: AppRadius.chip,
        onTap: open,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(13),
              ),
              clipBehavior: Clip.antiAlias,
              child: avatar == null
                  ? Icon(_icon, size: 21, color: tint)
                  : AppNetworkImage(
                      avatar,
                      cacheWidth: 120,
                      fit: BoxFit.cover,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.sentence,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 13.5,
                      height: 1.4,
                      fontWeight:
                          item.isUnread ? FontWeight.w600 : FontWeight.w500,
                      color: inkOn(context),
                    ),
                  ),
                  if (item.postBody != null && item.postBody!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        item.postBody!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 11.5,
                          color: ink3On(context),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (item.createdAt != null)
                  Text(
                    _ago(item.createdAt!),
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 11,
                      color: ink3On(context),
                    ),
                  ),
                const SizedBox(height: 6),
                // Always present, animated: reading a notification shrinks
                // the dot instead of removing it in one frame.
                IgnorePointer(
                  child: AnimatedScale(
                    scale: item.isUnread ? 1 : 0,
                    duration: const Duration(milliseconds: 220),
                    curve: AppCurves.standard,
                    child: AnimatedOpacity(
                      opacity: item.isUnread ? 1 : 0,
                      duration: const Duration(milliseconds: 220),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.signal,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _tint(BuildContext context, String type) => switch (type) {
        'like' => AppColors.coral,
        'follow' => AppColors.lav,
        'weather_warning' => errOn(context),
        'reminder' => AppColors.amber,
        _ => AppColors.deep,
      };

  IconData get _icon => switch (item.type) {
        'like' => Icons.favorite,
        'comment' => Icons.mode_comment_outlined,
        'reply' => Icons.reply,
        'mention' => Icons.alternate_email,
        'follow' => Icons.person_add_alt,
        'post' => Icons.photo_camera_outlined,
        'review' => Icons.fact_check_outlined,
        'reminder' => Icons.alarm,
        'weather_warning' => Icons.thunderstorm_outlined,
        _ => Icons.notifications_none,
      };
}

String _dayLabel(DateTime? when) {
  if (when == null) return 'Earlier';
  final now = DateTime.now();
  final day = DateTime(when.year, when.month, when.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  if (diff <= 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff < 7) return 'This week';
  return 'Earlier';
}

String _ago(DateTime when) {
  final diff = DateTime.now().difference(when);
  if (diff.inMinutes < 1) return 'now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  return '${(diff.inDays / 7).floor()}w';
}
