import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/dive_log.dart';
import '../../../core/settings/units.dart';
import '../../../core/supabase/supabase_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../chat_repository.dart';
import '../messages_screen.dart' show conversationsProvider;

/// Sends a dive to a buddy as a pre-filled message: the details they need to
/// log the same dive themselves.
Future<void> showSendDiveSheet(
  BuildContext context,
  WidgetRef ref,
  DiveLog log, {
  String? siteName,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _SendDiveSheet(log: log, siteName: siteName),
  );
}

class _SendDiveSheet extends ConsumerWidget {
  const _SendDiveSheet({required this.log, this.siteName});

  final DiveLog log;
  final String? siteName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A dive is for a diver, not a dive-centre thread.
    final threadsAsync = ref
        .watch(conversationsProvider)
        .whenData((threads) => threads.where((t) => !t.isOperator).toList());
    final text = Theme.of(context).textTheme;
    final title = siteName ?? 'a dive site';

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('SEND TO A BUDDY', style: text.labelMedium?.copyWith(
                    color: AppColors.ink3,
                    letterSpacing: 1.2,
                  )),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'They get the details of your dive at $title.',
                    style: text.bodySmall?.copyWith(color: AppColors.ink2),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.person_search_outlined),
              title: const Text('Message a diver by username'),
              onTap: () => _sendByUsername(context, ref),
            ),
            const Divider(height: 1),
            Expanded(
              child: AsyncValueWidget(
                value: threadsAsync,
                isEmpty: (items) => items.isEmpty,
                empty: const Center(
                  child: Text(
                    'No buddies yet',
                    style: TextStyle(color: AppColors.ink3),
                  ),
                ),
                data: (threads) => ListView.builder(
                  itemCount: threads.length,
                  itemBuilder: (context, i) {
                    final thread = threads[i];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.water,
                        foregroundImage: thread.avatarUrl != null
                            ? NetworkImage(thread.avatarUrl!)
                            : null,
                        child: Text(
                          thread.title.substring(0, 1).toUpperCase(),
                          style: text.labelLarge?.copyWith(
                            color: AppColors.deep,
                          ),
                        ),
                      ),
                      title: Text(thread.title),
                      subtitle: Text(
                        thread.username != null ? '@${thread.username}' : '',
                      ),
                      onTap: () => _send(
                        context,
                        ref,
                        otherId: thread.otherId,
                        existingConversationId: thread.conversationId,
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendByUsername(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final username = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Send dive to'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Username'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Send'),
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
    await _send(context, ref, otherId: row['id'] as String);
  }

  Future<void> _send(
    BuildContext context,
    WidgetRef ref, {
    required String otherId,
    String? existingConversationId,
  }) async {
    final client = ref.read(supabaseClientProvider);
    final me = client.auth.currentUser?.id;
    if (me == null) return;

    final units = ref.read(unitsProvider);
    final dateFormat = DateFormat.yMMMd();
    final body = 'I dived ${siteName ?? 'a site'} on '
        '${dateFormat.format(log.diveDate)}: '
        '${units.depth(log.maxDepthM)} for ${log.durationMin} min'
        '${log.buddyName != null && log.buddyName!.isNotEmpty ? ', with ${log.buddyName}' : ''}'
        '. Want to log it too?';

    try {
      final conversationId = await openConversation(
        client,
        me,
        otherId,
        existingId: existingConversationId,
      );
      await sendBuddyMessage(
        client,
        conversationId: conversationId,
        senderId: me,
        body: body,
      );
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dive sent')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not send: $error')),
        );
      }
    }
  }
}
