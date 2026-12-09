import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/dive_log.dart';
import '../../../core/settings/units.dart';
import '../../../core/supabase/supabase_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_messenger.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../chat_repository.dart';
import '../messages_screen.dart' show conversationsProvider;
import 'diver_search_sheet.dart';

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
    builder: (_) => DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (ctx, sc) =>
          _SendDiveSheet(log: log, siteName: siteName, scrollController: sc),
    ),
  );
}

class _SendDiveSheet extends ConsumerWidget {
  const _SendDiveSheet({
    required this.log,
    this.siteName,
    this.scrollController,
  });

  final DiveLog log;
  final String? siteName;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A dive is for a diver, not a dive-centre thread.
    final threadsAsync = ref
        .watch(conversationsProvider)
        .whenData((threads) => threads.where((t) => !t.isOperator).toList());
    final text = Theme.of(context).textTheme;
    final title = siteName ?? 'a dive site';

    return SafeArea(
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
                    color: ink3On(context),
                    letterSpacing: 1.2,
                  ),),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'They get the details of your dive at $title.',
                    style: text.bodySmall?.copyWith(color: ink2On(context)),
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
                empty: Center(
                  child: Text(
                    'No buddies yet',
                    style: TextStyle(color: ink3On(context)),
                  ),
                ),
                data: (threads) => ListView.builder(
                  controller: scrollController,
                  itemCount: threads.length,
                  itemBuilder: (context, i) {
                    final thread = threads[i];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: insetOn(context),
                        foregroundImage: thread.avatarUrl != null
                            ? CachedNetworkImageProvider(thread.avatarUrl!)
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
    );
  }

  Future<void> _sendByUsername(BuildContext context, WidgetRef ref) async {
    final otherId = await DiverSearchSheet.pick(context);
    if (otherId == null || !context.mounted) return;
    await _send(context, ref, otherId: otherId);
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
        AppMessenger.error(context, "Couldn't send the dive. Try again.");
      }
    }
  }
}
