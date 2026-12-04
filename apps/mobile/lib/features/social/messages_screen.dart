import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import 'widgets/diver_search_sheet.dart';
import 'widgets/moderation_sheet.dart';
import 'widgets/profile_qr_sheet.dart';

/// One row of the buddies list: the other diver, their last line and when.
/// A dive-centre thread reuses it with [isOperator] set and [otherId] holding
/// the operator id.
class BuddyThread {
  const BuddyThread({
    required this.conversationId,
    required this.otherId,
    required this.title,
    this.username,
    this.avatarUrl,
    this.preview,
    this.lastAt,
    this.mine = false,
    this.isOperator = false,
  });

  final String conversationId;

  /// The other diver, or the operator id for a centre thread.
  final String otherId;
  final String title;
  final String? username;
  final String? avatarUrl;
  final String? preview;
  final DateTime? lastAt;
  final bool mine;
  final bool isOperator;
}

/// Buddies come from the conversations the diver is part of. Read straight
/// from Supabase (RLS scopes both tables to the participant), so the list works
/// with the API undeployed.
final conversationsProvider = FutureProvider<List<BuddyThread>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final me = ref.watch(currentUserProvider);
  if (me == null) return const [];

  final rows = await client
      .from('buddy_conversations')
      .select('id, participant_a, participant_b, operator_id, last_message_at')
      .or('participant_a.eq.${me.id},participant_b.eq.${me.id}')
      .order('last_message_at', ascending: false, nullsFirst: false);
  final conversations = (rows as List).cast<Map<String, dynamic>>();
  if (conversations.isEmpty) return const [];

  final otherIds = conversations
      .where((c) => c['operator_id'] == null)
      .map((c) => c['participant_a'] == me.id
          ? c['participant_b'] as String
          : c['participant_a'] as String,)
      .toSet()
      .toList();
  final operatorIds = conversations
      .map((c) => c['operator_id'] as String?)
      .whereType<String>()
      .toSet()
      .toList();
  final convIds = conversations.map((c) => c['id'] as String).toList();

  final users = <String, Map<String, dynamic>>{};
  if (otherIds.isNotEmpty) {
    final userRows = await client
        .from('users')
        .select('id, username, full_name, avatar_url')
        .inFilter('id', otherIds);
    for (final u in (userRows as List).cast<Map<String, dynamic>>()) {
      users[u['id'] as String] = u;
    }
  }

  final centres = <String, String>{};
  if (operatorIds.isNotEmpty) {
    final opRows = await client
        .from('operators')
        .select('id, name')
        .inFilter('id', operatorIds);
    for (final o in (opRows as List).cast<Map<String, dynamic>>()) {
      centres[o['id'] as String] = (o['name'] as String?) ?? 'Dive centre';
    }
  }

  final messageRows = await client
      .from('buddy_messages')
      .select('conversation_id, sender_id, body, created_at')
      .inFilter('conversation_id', convIds)
      .order('created_at', ascending: false)
      .limit(300);
  final lastByConv = <String, Map<String, dynamic>>{};
  for (final m in (messageRows as List).cast<Map<String, dynamic>>()) {
    lastByConv.putIfAbsent(m['conversation_id'] as String, () => m);
  }

  return [
    for (final c in conversations)
      _threadFor(c, me.id, users, centres, lastByConv),
  ];
});

BuddyThread _threadFor(
  Map<String, dynamic> c,
  String meId,
  Map<String, Map<String, dynamic>> users,
  Map<String, String> centres,
  Map<String, Map<String, dynamic>> lastByConv,
) {
  final last = lastByConv[c['id']];
  final lastAt = DateTime.tryParse(
    (last?['created_at'] ?? c['last_message_at']) as String? ?? '',
  );
  final mine = last?['sender_id'] == meId;

  final operatorId = c['operator_id'] as String?;
  if (operatorId != null) {
    return BuddyThread(
      conversationId: c['id'] as String,
      otherId: operatorId,
      title: centres[operatorId] ?? 'Dive centre',
      preview: last?['body'] as String?,
      mine: mine,
      lastAt: lastAt,
      isOperator: true,
    );
  }

  final otherId = _otherId(c, meId);
  final user = users[otherId];
  return BuddyThread(
    conversationId: c['id'] as String,
    otherId: otherId,
    title: _nameFor(user),
    username: user?['username'] as String?,
    avatarUrl: user?['avatar_url'] as String?,
    preview: last?['body'] as String?,
    mine: mine,
    lastAt: lastAt,
  );
}

String _otherId(Map<String, dynamic> conversation, String meId) =>
    conversation['participant_a'] == meId
        ? conversation['participant_b'] as String
        : conversation['participant_a'] as String;

String _nameFor(Map<String, dynamic>? user) {
  final name = (user?['full_name'] as String?)?.trim();
  if (name != null && name.isNotEmpty) return name;
  final username = (user?['username'] as String?)?.trim();
  if (username != null && username.isNotEmpty) return '@$username';
  return 'Diver';
}

class MessagesScreen extends ConsumerWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final convAsync = ref.watch(conversationsProvider);

    return AppScaffold(
      title: 'Buddies',
      actions: [
        IconButton(
          icon: const Icon(Icons.qr_code_2),
          tooltip: 'My diver card',
          onPressed: () => showProfileQrSheet(context, ref),
        ),
        IconButton(
          icon: const Icon(Icons.person_search_outlined),
          tooltip: 'Start a chat',
          onPressed: () => _startChat(context, ref),
        ),
      ],
      body: AsyncValueWidget(
        value: convAsync,
        isEmpty: (items) => items.isEmpty,
        empty: EmptyState(
          icon: Icons.forum_outlined,
          title: 'No buddies yet',
          subtitle: 'Start a chat with a diver — messages sync in real time.',
          actionLabel: 'Find a diver',
          onAction: () => _startChat(context, ref),
        ),
        data: (items) {
          final scheme = Theme.of(context).colorScheme;
          final textTheme = Theme.of(context).textTheme;
          final languageCode = Localizations.localeOf(context).languageCode;

          return ListView.separated(
            padding: EdgeInsets.only(
        top: AppSpacing.sm,
        bottom: BottomPadding.of(context, minimum: AppSpacing.sm),
      ),
            itemCount: items.length,
            separatorBuilder: (_, __) => Divider(
              height: 1,
              color: scheme.outlineVariant,
            ),
            itemBuilder: (context, index) {
              final thread = items[index];
              return InkWell(
                onTap: () => context.push(
                  thread.isOperator
                      ? '/messages/op/${thread.otherId}'
                          '?conv=${thread.conversationId}'
                      : '/messages/${thread.otherId}'
                          '?conv=${thread.conversationId}',
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      _Avatar(
                        name: thread.title,
                        avatarUrl: thread.avatarUrl,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(thread.title, style: textTheme.titleMedium),
                            const SizedBox(height: 2),
                            Text(
                              thread.preview == null || thread.preview!.isEmpty
                                  ? 'No messages yet'
                                  : '${thread.mine ? 'You: ' : ''}'
                                      '${thread.preview}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            thread.lastAt != null
                                ? thread.lastAt!.toLocal().formattedDateTime(languageCode)
                                : '',
                            style: textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      if (!thread.isOperator)
                        IconButton(
                          icon: const Icon(Icons.more_vert, size: 18),
                          tooltip: 'Report or block',
                          onPressed: () async {
                            final result = await showModerationSheet(
                              context,
                              ref: ref,
                              userId: thread.otherId,
                            );
                            if (result != null) {
                              ref.invalidate(conversationsProvider);
                            }
                          },
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  /// Starts a conversation with a diver picked from the directory. The old
  /// flow asked for an exact username, which is unforgiving on a phone.
  Future<void> _startChat(BuildContext context, WidgetRef ref) async {
    final otherId = await DiverSearchSheet.pick(context);
    if (otherId == null || !context.mounted) return;
    context.push('/messages/$otherId');
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.avatarUrl});

  final String name;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.water,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.rule),
        image: avatarUrl != null
            ? DecorationImage(
                image: NetworkImage(avatarUrl!),
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: avatarUrl == null
          ? Text(
              name.substring(0, 1).toUpperCase(),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppColors.deep,
                  ),
            )
          : null,
    );
  }
}
