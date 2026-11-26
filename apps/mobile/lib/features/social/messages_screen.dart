import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import 'widgets/moderation_sheet.dart';
import 'widgets/profile_qr_sheet.dart';

/// One row of the buddies list: the other diver, their last line and when.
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
  });

  final String conversationId;
  final String otherId;
  final String title;
  final String? username;
  final String? avatarUrl;
  final String? preview;
  final DateTime? lastAt;
  final bool mine;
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
      .select('id, participant_a, participant_b, last_message_at')
      .or('participant_a.eq.${me.id},participant_b.eq.${me.id}')
      .order('last_message_at', ascending: false, nullsFirst: false);
  final conversations = (rows as List).cast<Map<String, dynamic>>();
  if (conversations.isEmpty) return const [];

  final otherIds = conversations
      .map((c) => c['participant_a'] == me.id
          ? c['participant_b'] as String
          : c['participant_a'] as String)
      .toSet()
      .toList();
  final convIds = conversations.map((c) => c['id'] as String).toList();

  final userRows = await client
      .from('users')
      .select('id, username, full_name, avatar_url')
      .inFilter('id', otherIds);
  final users = {
    for (final u in (userRows as List).cast<Map<String, dynamic>>())
      u['id'] as String: u,
  };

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
      BuddyThread(
        conversationId: c['id'] as String,
        otherId: c['participant_a'] == me.id
            ? c['participant_b'] as String
            : c['participant_a'] as String,
        title: _nameFor(users, c, me.id),
        username: users[_otherId(c, me.id)]?['username'] as String?,
        avatarUrl: users[_otherId(c, me.id)]?['avatar_url'] as String?,
        preview: lastByConv[c['id']]?['body'] as String?,
        mine: lastByConv[c['id']]?['sender_id'] == me.id,
        lastAt: DateTime.tryParse(
          (lastByConv[c['id']]?['created_at'] ?? c['last_message_at']) as String? ??
              '',
        ),
      ),
  ];
});

String _otherId(Map<String, dynamic> conversation, String meId) =>
    conversation['participant_a'] == meId
        ? conversation['participant_b'] as String
        : conversation['participant_a'] as String;

String _nameFor(
  Map<String, Map<String, dynamic>> users,
  Map<String, dynamic> conversation,
  String meId,
) {
  final user = users[_otherId(conversation, meId)];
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
          final dateFormat = DateFormat.yMMMd().add_jm();

          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            itemCount: items.length,
            separatorBuilder: (_, __) => Divider(
              height: 1,
              color: scheme.outlineVariant,
            ),
            itemBuilder: (context, index) {
              final thread = items[index];
              return InkWell(
                onTap: () => context.push(
                  '/messages/${thread.otherId}?conv=${thread.conversationId}',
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
                                ? dateFormat.format(thread.lastAt!.toLocal())
                                : '',
                            style: textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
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

  /// Starts a conversation by username. The username is resolved through the
  /// users table (public read) and the thread opens straight away.
  Future<void> _startChat(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final username = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Message a diver'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Username',
            hintText: 'e.g. kim_dives',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Open chat'),
          ),
        ],
      ),
    );
    if (username == null || username.isEmpty || !context.mounted) return;

    final client = ref.read(supabaseClientProvider);
    final row = await client
        .from('users')
        .select('id')
        .eq('username', username.replaceFirst('@', '').trim())
        .maybeSingle();
    if (!context.mounted) return;
    if (row == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No diver called @$username')),
      );
      return;
    }
    context.push('/messages/${row['id']}');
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
