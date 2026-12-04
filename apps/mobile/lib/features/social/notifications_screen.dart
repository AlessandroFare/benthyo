import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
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

    return AppScaffold(
      title: 'Notifications',
      actions: [
        if (unread > 0)
          IconButton(
            icon: const Icon(Icons.done_all),
            tooltip: 'Mark all as read',
            onPressed: () =>
                ref.read(notificationsRepositoryProvider).markAllRead(),
          ),
      ],
      body: AsyncValueWidget(
        value: listAsync,
        isEmpty: (items) => items.isEmpty,
        empty: const EmptyState(
          icon: Icons.notifications_none,
          title: 'Nothing yet',
          subtitle:
              'Likes, comments, mentions and new followers will land here.',
        ),
        data: (items) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(notificationsProvider),
          child: ListView.separated(
            padding: EdgeInsets.only(bottom: BottomPadding.of(context)),
            itemCount: items.length,
            separatorBuilder: (_, __) =>
                const Divider(height: 1, color: AppColors.rule),
            itemBuilder: (context, i) => _NotificationTile(item: items[i]),
          ),
        ),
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
    final textTheme = Theme.of(context).textTheme;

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

    return InkWell(
      onTap: open,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _NotificationAvatar(item: item),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.sentence,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight:
                          item.isUnread ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                  if (item.postBody != null && item.postBody!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        item.postBody!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall
                            ?.copyWith(color: ink3On(context)),
                      ),
                    ),
                  if (item.createdAt != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        _ago(item.createdAt!),
                        style:
                            textTheme.labelSmall?.copyWith(color: ink3On(context)),
                      ),
                    ),
                ],
              ),
            ),
            if (item.isUnread)
              Container(
                margin: const EdgeInsets.only(top: 6, left: AppSpacing.xs),
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.signal,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NotificationAvatar extends StatelessWidget {
  const _NotificationAvatar({required this.item});

  final AppNotification item;

  @override
  Widget build(BuildContext context) {
    final avatar = item.actorAvatarUrl;
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.water,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.rule),
        image: avatar != null
            ? DecorationImage(image: NetworkImage(avatar), fit: BoxFit.cover)
            : null,
      ),
      child: avatar == null
          ? Icon(_icon, size: 18, color: AppColors.deep)
          : null,
    );
  }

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

String _ago(DateTime when) {
  final diff = DateTime.now().difference(when);
  if (diff.inMinutes < 1) return 'now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return '${(diff.inDays / 7).floor()}w ago';
}
