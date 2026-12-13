import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/sound/app_sound.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/spring_sheet.dart';
import '../../core/widgets/ui_kit.dart';
import 'chat_repository.dart';
import 'messages_screen.dart';
import 'widgets/moderation_sheet.dart';

const _reactionEmoji = ['👍', '❤️', '😂', '🎉', '🐠', '🦈'];

/// Buddy chat. Messages and reactions are read and written straight from
/// Supabase and stream live, so the screen does not depend on the API.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    super.key,
    this.recipientId,
    this.operatorId,
    this.title = 'Chat',
    this.conversationId,
  }) : assert(
          recipientId != null || operatorId != null,
          'ChatScreen needs a recipientId or an operatorId',
        );

  /// The other diver, for a buddy DM.
  final String? recipientId;

  /// The dive centre, for a diver <-> operator thread.
  final String? operatorId;

  final String title;
  final String? conversationId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> _reactions = [];
  String? _conversationId;
  late String _title = widget.title;
  RealtimeChannel? _channel;
  bool _loading = true;
  bool _showReactHint = false;

  /// True when the first read failed (offline, schema error). Kept apart from
  /// an empty thread so the diver does not think their messages were deleted.
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _conversationId = widget.conversationId;
    _loadReactHint();
    _bootstrap();
  }

  Future<void> _loadReactHint() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(
      () => _showReactHint =
          !(prefs.getBool('hint_longpress_react_seen') ?? false),
    );
  }

  Future<void> _dismissReactHint() async {
    if (!_showReactHint) return;
    setState(() => _showReactHint = false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hint_longpress_react_seen', true);
  }

  Future<void> _bootstrap() async {
    try {
      await _loadTitle();
      await _resolveConversationId();
      await _loadMessages();
      _subscribeRealtime();
      if (mounted) setState(() => _loadFailed = false);
    } catch (_) {
      // A failed read (offline, or a schema the server does not have yet) must
      // be distinguishable from an empty thread: an empty state here would read
      // as "your messages are gone".
      if (mounted) {
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
      }
    }
  }

  /// A diver <-> centre thread is titled with the centre's name; the buddy DM
  /// keeps whatever the caller passed.
  Future<void> _loadTitle() async {
    final operatorId = widget.operatorId;
    if (operatorId == null) return;
    final row = await ref
        .read(supabaseClientProvider)
        .from('operators')
        .select('name')
        .eq('id', operatorId)
        .maybeSingle();
    final name = row?['name'] as String?;
    if (name != null && name.isNotEmpty && mounted) {
      setState(() => _title = name);
    }
  }

  Future<void> _resolveConversationId() async {
    if (_conversationId != null) return;

    final supabase = ref.read(supabaseClientProvider);
    final me = supabase.auth.currentUser?.id;
    if (me == null) return;

    final operatorId = widget.operatorId;
    if (operatorId != null) {
      final row = await supabase
          .from('buddy_conversations')
          .select('id')
          .eq('operator_id', operatorId)
          .eq('participant_a', me)
          .maybeSingle();
      if (row != null && mounted) {
        setState(() => _conversationId = row['id'] as String);
      }
      return;
    }

    final other = widget.recipientId;
    if (other == null) return;
    final a = me.compareTo(other) < 0 ? me : other;
    final b = me.compareTo(other) < 0 ? other : me;

    final row = await supabase
        .from('buddy_conversations')
        .select('id')
        .eq('participant_a', a)
        .eq('participant_b', b)
        .maybeSingle();

    if (row != null && mounted) {
      setState(() => _conversationId = row['id'] as String);
    }
  }

  Future<void> _loadMessages() async {
    final convId = _conversationId;
    if (convId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final client = ref.read(supabaseClientProvider);
    final rows = await client
        .from('buddy_messages')
        .select()
        .eq('conversation_id', convId)
        .order('created_at', ascending: false);
    // Newest first: the list renders reversed, anchoring the newest message
    // at the bottom. Sorting here too keeps that invariant even if the
    // server ever stops honouring the order clause.
    final messages = (rows as List).cast<Map<String, dynamic>>()
      ..sort(
        (a, b) => (b['created_at'] as String? ?? '')
            .compareTo(a['created_at'] as String? ?? ''),
      );

    final ids = messages.map((m) => m['id']).whereType<String>().toList();
    final reactions = ids.isEmpty
        ? <Map<String, dynamic>>[]
        : (await client
                .from('buddy_message_reactions')
                .select('message_id, user_id, emoji')
                .inFilter('message_id', ids) as List)
            .cast<Map<String, dynamic>>();

    if (!mounted) return;
    setState(() {
      _messages = messages;
      _reactions = reactions;
      _loading = false;
    });
    _scrollToBottom();
  }

  void _subscribeRealtime() {
    final convId = _conversationId;
    if (convId == null) return;

    final supabase = ref.read(supabaseClientProvider);
    _channel?.unsubscribe();

    _channel = supabase
        .channel('buddy-chat-$convId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'buddy_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: convId,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            if (record.isEmpty) return;
            final id = record['id'] as String?;
            if (id != null && _messages.any((m) => m['id'] == id)) return;
            setState(() {
              _messages = [Map<String, dynamic>.from(record), ..._messages];
            });
            _scrollToBottom();
          },
        )
        // Reactions carry no conversation_id, so no filter: RLS decides what
        // this client may see.
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'buddy_message_reactions',
          callback: (payload) {
            final record = payload.newRecord;
            final id = record['message_id'] as String?;
            if (id == null ||
                !_messages.any((m) => m['id'] == id) ||
                _reactions.any(
                  (r) =>
                      r['message_id'] == id &&
                      r['user_id'] == record['user_id'] &&
                      r['emoji'] == record['emoji'],
                )) {
              return;
            }
            setState(() {
              _reactions = [..._reactions, Map<String, dynamic>.from(record)];
            });
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'buddy_message_reactions',
          callback: (payload) {
            final old = payload.oldRecord;
            setState(() {
              _reactions = _reactions
                  .where(
                    (r) => !(r['message_id'] == old['message_id'] &&
                        r['user_id'] == old['user_id'] &&
                        r['emoji'] == old['emoji']),
                  )
                  .toList();
            });
          },
        )
        .subscribe();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    final client = ref.read(supabaseClientProvider);
    final me = client.auth.currentUser?.id;
    if (me == null) return;

    try {
      // The conversation row must exist before the message can reference it.
      if (_conversationId == null) await _ensureConversation(me);
      final convId = _conversationId;
      if (convId == null) {
        throw StateError('no conversation yet');
      }

      final row = await client
          .from('buddy_messages')
          .insert({
            'conversation_id': convId,
            'sender_id': me,
            'body': text,
          })
          .select()
          .single();
      if (!mounted) return;
      // Clear only after the row lands, so a rejected send keeps the text.
      _controller.clear();
      AppSound.play(SoundMoment.send);
      final id = row['id'] as String?;
      if (id != null && !_messages.any((m) => m['id'] == id)) {
        setState(() => _messages = [row, ..._messages]);
        _scrollToBottom();
      }
    } catch (error) {
      if (mounted) {
        AppMessenger.error(
          context,
          "Couldn't send. Check your connection and try again.",
        );
      }
    }
  }

  Future<void> _ensureConversation(String me) async {
    final client = ref.read(supabaseClientProvider);
    final operatorId = widget.operatorId;
    final id = operatorId != null
        ? await openOperatorConversation(client, me, operatorId)
        : await openConversation(client, me, widget.recipientId!);
    if (mounted) {
      setState(() => _conversationId = id);
      _subscribeRealtime();
    }
  }

  Future<void> _toggleReaction(String messageId, String emoji) async {
    final client = ref.read(supabaseClientProvider);
    final me = client.auth.currentUser?.id;
    if (me == null) return;
    final mine = _reactions.any(
      (r) =>
          r['message_id'] == messageId &&
          r['user_id'] == me &&
          r['emoji'] == emoji,
    );
    // Optimistic: the realtime event confirms it shortly.
    setState(() {
      if (mine) {
        _reactions = _reactions
            .where(
              (r) => !(r['message_id'] == messageId &&
                  r['user_id'] == me &&
                  r['emoji'] == emoji),
            )
            .toList();
      } else {
        _reactions = [
          ..._reactions,
          {'message_id': messageId, 'user_id': me, 'emoji': emoji},
        ];
      }
    });
    try {
      if (mine) {
        await client
            .from('buddy_message_reactions')
            .delete()
            .eq('message_id', messageId)
            .eq('user_id', me)
            .eq('emoji', emoji);
      } else {
        await client.from('buddy_message_reactions').insert({
          'message_id': messageId,
          'user_id': me,
          'emoji': emoji,
        });
      }
    } catch (_) {
      // Roll back the optimistic change if the write was rejected.
      await _loadMessages();
    }
  }

  void _scrollToBottom() {
    // The list is reversed: offset 0 is the bottom (newest message).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Emoji → the users who picked it, for one message.
  Map<String, List<String>> _reactionsFor(String messageId) {
    final out = <String, List<String>>{};
    for (final r in _reactions) {
      if (r['message_id'] != messageId) continue;
      final emoji = r['emoji'] as String?;
      final user = r['user_id'] as String?;
      if (emoji == null || user == null) continue;
      out.putIfAbsent(emoji, () => []).add(user);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(supabaseClientProvider).auth.currentUser?.id;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final recipientId = widget.recipientId;
    return PrimaryScrollController(
      controller: _scrollController,
      child: AppScaffold(
        body: Column(
          children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Row(
                  children: [
                    AppIconButton(
                      icon: Icons.arrow_back,
                      tooltip: 'Back',
                      size: 40,
                      iconSize: 20,
                      radius: 20,
                      onTap: () => context.pop(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Barlow Condensed',
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    if (recipientId != null)
                      AppIconButton(
                        icon: Icons.more_vert,
                        tooltip: 'Report or block',
                        size: 40,
                        iconSize: 20,
                        radius: 20,
                        onTap: () async {
                          final result = await showModerationSheet(
                            context,
                            ref: ref,
                            userId: recipientId,
                          );
                          if (result == ModerationResult.blocked &&
                              context.mounted) {
                            ref.invalidate(conversationsProvider);
                            context.pop();
                          }
                        },
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _loadFailed
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.cloud_off_outlined, size: 44),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  "Can't reach your messages",
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  'Check your connection and try again.',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: ink3On(context)),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      _loading = true;
                                      _loadFailed = false;
                                    });
                                    _bootstrap();
                                  },
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Try again'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : _messages.isEmpty
                          ? const EmptyState(
                              icon: Icons.chat_bubble_outline,
                              title: 'No messages yet',
                              subtitle:
                                  'Say hello — messages sync in real time.\n'
                                  'Long-press a message to react.',
                            )
                          : ListView.builder(
                              controller: _scrollController,
                              // Reversed + newest-first data: the newest message
                              // sits at the bottom and the thread opens anchored
                              // there, like a real chat.
                              reverse: true,
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.lg,
                                AppSpacing.md,
                                AppSpacing.lg,
                                AppSpacing.md,
                              ),
                              itemCount: _messages.length,
                              itemBuilder: (context, index) {
                                final msg = _messages[index];
                                final id = msg['id'] as String? ?? '';
                                final mine = msg['sender_id'] == me;
                                final reactions = _reactionsFor(id);
                                return Align(
                                  alignment: mine
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Column(
                                    crossAxisAlignment: mine
                                        ? CrossAxisAlignment.end
                                        : CrossAxisAlignment.start,
                                    children: [
                                      GestureDetector(
                                        onLongPress: () => id.isEmpty
                                            ? null
                                            : _showReactionPicker(id),
                                        child: Container(
                                          margin: const EdgeInsets.only(
                                            bottom: 4,
                                          ),
                                          constraints: BoxConstraints(
                                            maxWidth: MediaQuery.sizeOf(context)
                                                    .width *
                                                0.78,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: mine
                                                ? AppColors.deep
                                                : cardOn(context),
                                            borderRadius: BorderRadius.only(
                                              topLeft:
                                                  const Radius.circular(18),
                                              topRight:
                                                  const Radius.circular(18),
                                              bottomLeft: Radius.circular(
                                                mine ? 18 : 4,
                                              ),
                                              bottomRight: Radius.circular(
                                                mine ? 4 : 18,
                                              ),
                                            ),
                                            boxShadow: mine
                                                ? null
                                                : softShadow(
                                                    context,
                                                    y: 4,
                                                    blur: 12,
                                                  ),
                                          ),
                                          child: Text(
                                            msg['body'] as String? ?? '',
                                            style:
                                                textTheme.bodyMedium?.copyWith(
                                              color: mine
                                                  ? Colors.white
                                                  : inkOn(context),
                                              height: 1.4,
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (reactions.isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: AppSpacing.sm,
                                          ),
                                          child: Wrap(
                                            spacing: 4,
                                            children: [
                                              for (final entry
                                                  in reactions.entries)
                                                _ReactionChip(
                                                  emoji: entry.key,
                                                  count: entry.value.length,
                                                  mine: entry.value
                                                      .contains(me ?? ''),
                                                  onTap: () => _toggleReaction(
                                                    id,
                                                    entry.key,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
            ),
            if (_showReactHint && _messages.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  0,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Long-press a message to react.',
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            Container(
              color: groundOn(context),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.only(left: 16, right: 4),
                          decoration: BoxDecoration(
                            color: cardOn(context),
                            borderRadius: BorderRadius.circular(AppRadius.full),
                            border: Border.all(color: ruleOn(context)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _controller,
                                  maxLength: 2000,
                                  minLines: 1,
                                  maxLines: 4,
                                  textInputAction: TextInputAction.send,
                                  decoration: const InputDecoration(
                                    hintText: 'Message',
                                    counterText: '',
                                    isDense: true,
                                    filled: false,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    contentPadding: EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                  ),
                                  onSubmitted: (_) => _send(),
                                ),
                              ),
                              Material(
                                color: AppColors.deep,
                                shape: const CircleBorder(),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: _send,
                                  child: const SizedBox(
                                    width: 44,
                                    height: 44,
                                    child: Icon(
                                      Icons.send,
                                      size: 19,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showReactionPicker(String messageId) {
    _dismissReactHint();
    showSpringBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final emoji in _reactionEmoji)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Navigator.pop(ctx);
                    _toggleReaction(messageId, emoji);
                  },
                  child: Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    child: Text(emoji, style: const TextStyle(fontSize: 26)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReactionChip extends StatelessWidget {
  const _ReactionChip({
    required this.emoji,
    required this.count,
    required this.mine,
    required this.onTap,
  });

  final String emoji;
  final int count;
  final bool mine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: mine
              ? AppColors.signal.withValues(alpha: 0.18)
              : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(
            color: mine ? AppColors.signal : scheme.outline,
          ),
        ),
        child: Text(
          count > 1 ? '$emoji $count' : emoji,
          style: const TextStyle(fontSize: 13),
        ),
      ),
    );
  }
}
