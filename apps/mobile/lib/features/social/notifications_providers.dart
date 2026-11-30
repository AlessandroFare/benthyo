import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_client.dart';

/// One line in the inbox. Rows are written by database triggers (migration
/// 080), never by the client, so nothing here can be forged; the client only
/// reads them and marks them read.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.createdAt,
    this.readAt,
    this.actorUsername,
    this.actorName,
    this.actorAvatarUrl,
    this.postId,
    this.commentId,
    this.postBody,
    this.subjectKind,
    this.subjectStatus,
  });

  final String id;
  final String type;
  final DateTime? createdAt;
  final DateTime? readAt;
  final String? actorUsername;
  final String? actorName;
  final String? actorAvatarUrl;
  final String? postId;
  final String? commentId;
  final String? postBody;

  /// For a `review` notice: which queue was decided ('site' or 'claim') and how
  /// it ended ('approved' or 'rejected').
  final String? subjectKind;
  final String? subjectStatus;

  bool get isUnread => readAt == null;

  String get actor => actorName?.trim().isNotEmpty == true
      ? actorName!.trim()
      : actorUsername?.trim().isNotEmpty == true
          ? '@${actorUsername!.trim()}'
          : 'A diver';

  /// What happened, in one sentence.
  String get sentence => switch (type) {
        'like' => '$actor liked your post',
        'comment' => '$actor commented on your post',
        'reply' => '$actor replied to your comment',
        'mention' => '$actor mentioned you',
        'follow' => '$actor started following you',
        'post' => '$actor shared a new dive highlight',
        // A decision is about the diver's own filing, so it names no one.
        'review' => switch ((subjectKind, subjectStatus)) {
            ('site', 'approved') => 'Your dive site suggestion was approved',
            ('site', 'rejected') => 'Your dive site suggestion was declined',
            ('claim', 'approved') => 'Your dive centre claim was approved',
            ('claim', 'rejected') => 'Your dive centre claim was declined',
            _ => 'Your submission was reviewed',
          },
        // The centre or the app nudging a diver about a held seat.
        'reminder' => 'Your dive trip is in the next two days',
        'weather_warning' => 'The centre flagged the sea on your trip',
        _ => '$actor sent you a notification',
      };

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final actor = json['actor'] as Map<String, dynamic>?;
    final post = json['post'] as Map<String, dynamic>?;
    return AppNotification(
      id: json['id'] as String,
      type: json['type'] as String? ?? 'post',
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      readAt: DateTime.tryParse(json['read_at'] as String? ?? ''),
      actorUsername: actor?['username'] as String?,
      actorName: actor?['full_name'] as String?,
      actorAvatarUrl: actor?['avatar_url'] as String?,
      postId: json['post_id'] as String?,
      commentId: json['comment_id'] as String?,
      postBody: post?['body'] as String?,
      subjectKind: json['subject_kind'] as String?,
      subjectStatus: json['subject_status'] as String?,
    );
  }
}

const _notificationSelect =
    '*, actor:users!actor_id(id, username, full_name, avatar_url), '
    'post:social_feed_posts!post_id(id, body)';

final notificationsProvider =
    FutureProvider<List<AppNotification>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final userId = client.auth.currentUser?.id;
  if (userId == null) return const [];
  // The inbox is the one screen every diver opens before a trip: mint any
  // departure reminder still owed here. The function is idempotent, so a
  // refresh never duplicates one.
  try {
    await client.rpc<dynamic>('departure_reminders');
  } catch (_) {
    // A reminder is a nicety; never block the inbox on it.
  }
  final rows = await client
      .from('notifications')
      .select(_notificationSelect)
      .order('created_at', ascending: false)
      .limit(60);
  return (rows as List)
      .cast<Map<String, dynamic>>()
      .map(AppNotification.fromJson)
      .toList(growable: false);
});

/// The number on the bell.
final unreadNotificationsProvider = Provider<int>((ref) {
  final list = ref.watch(notificationsProvider).valueOrNull;
  if (list == null) return 0;
  return list.where((n) => n.isUnread).length;
});

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(supabaseClientProvider), ref),
);

class NotificationsRepository {
  NotificationsRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  Future<void> markRead(String id) async {
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id);
    _ref.invalidate(notificationsProvider);
  }

  Future<void> markAllRead() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('recipient_id', userId)
        .isFilter('read_at', null);
    _ref.invalidate(notificationsProvider);
  }

  Future<void> clear() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    await _client.from('notifications').delete().eq('recipient_id', userId);
    _ref.invalidate(notificationsProvider);
  }
}
