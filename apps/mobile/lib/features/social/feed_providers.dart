import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_client.dart';

/// The public dive feed. `photo_url` is set when the post carries a picture.
final socialFeedProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final data = await client
      .from('social_feed_posts')
      .select(_feedPostSelect)
      .order('created_at', ascending: false)
      .limit(40);
  return (data as List).cast<Map<String, dynamic>>();
});

/// One centre's own posts, newest first, for its Updates section.
final operatorFeedProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>(
        (ref, operatorId) async {
  final client = ref.watch(supabaseClientProvider);
  final data = await client
      .from('social_feed_posts')
      .select(_feedPostSelect)
      .eq('operator_id', operatorId)
      .order('created_at', ascending: false)
      .limit(10);
  return (data as List).cast<Map<String, dynamic>>();
});

/// One dive centre the signed-in diver works at, offered as a page to post as.
class OperatorPage {
  const OperatorPage({required this.id, required this.name});

  final String id;
  final String name;
}

/// The centres whose page the diver may post as. RLS shows a member only their
/// own `operator_users` rows, so this is exactly their own pages.
final myOperatorPagesProvider = FutureProvider<List<OperatorPage>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final userId = client.auth.currentUser?.id;
  if (userId == null) return const [];
  final rows = await client
      .from('operator_users')
      .select('operator:operators!operator_id(id, name)')
      .eq('user_id', userId);
  final pages = <OperatorPage>[];
  for (final row in (rows as List).cast<Map<String, dynamic>>()) {
    final op = row['operator'] as Map<String, dynamic>?;
    if (op == null) continue;
    pages.add(
      OperatorPage(
        id: op['id'] as String,
        name: op['name'] as String? ?? 'Dive centre',
      ),
    );
  }
  return pages;
});

class FeedComment {
  const FeedComment({
    required this.id,
    required this.postId,
    required this.userId,
    required this.body,
    required this.createdAt,
    this.parentId,
    this.authorName,
    this.authorUsername,
  });

  final String id;
  final String postId;
  final String? parentId;
  final String userId;
  final String body;
  final DateTime createdAt;
  final String? authorName;
  final String? authorUsername;

  String get displayName {
    final name = authorName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final username = authorUsername?.trim();
    if (username != null && username.isNotEmpty) return username;
    return 'Diver';
  }

  factory FeedComment.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>?;
    return FeedComment(
      id: json['id'] as String,
      postId: json['post_id'] as String,
      parentId: json['parent_id'] as String?,
      userId: json['user_id'] as String,
      body: json['body'] as String? ?? '',
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime(2000),
      authorName: user?['full_name'] as String?,
      authorUsername: user?['username'] as String?,
    );
  }
}

class FeedInteractions {
  const FeedInteractions({
    required this.likedPostIds,
    required this.likeCounts,
    required this.commentsByPost,
  });

  final Set<String> likedPostIds;
  final Map<String, int> likeCounts;
  final Map<String, List<FeedComment>> commentsByPost;

  static const empty = FeedInteractions(
    likedPostIds: {},
    likeCounts: {},
    commentsByPost: {},
  );

  bool isLiked(String postId) => likedPostIds.contains(postId);
  int likeCount(String postId) => likeCounts[postId] ?? 0;
  int commentCount(String postId) => commentsByPost[postId]?.length ?? 0;
  List<FeedComment> comments(String postId) =>
      commentsByPost[postId] ?? const [];
}

/// Likes and comments for [ids], read in two queries and grouped in Dart (no
/// denormalised counters to keep in sync). Shared by the feed and the
/// single-post permalink so the two can never drift.
Future<FeedInteractions> loadFeedInteractions(
  Ref ref,
  List<String> ids,
) async {
  if (ids.isEmpty) return FeedInteractions.empty;

  final client = ref.watch(supabaseClientProvider);
  final user = ref.watch(currentUserProvider);

  final likeRows = await client
      .from('feed_post_likes')
      .select('post_id, user_id')
      .inFilter('post_id', ids);
  final commentRows = await client
      .from('feed_post_comments')
      .select(
        'id, post_id, parent_id, user_id, body, created_at, '
        'user:users!user_id(username, full_name)',
      )
      .inFilter('post_id', ids)
      .order('created_at');

  final likedPostIds = <String>{};
  final likeCounts = <String, int>{};
  for (final row in (likeRows as List).cast<Map<String, dynamic>>()) {
    final postId = row['post_id'] as String?;
    if (postId == null) continue;
    likeCounts[postId] = (likeCounts[postId] ?? 0) + 1;
    if (user != null && row['user_id'] == user.id) likedPostIds.add(postId);
  }

  final commentsByPost = <String, List<FeedComment>>{};
  for (final row in (commentRows as List).cast<Map<String, dynamic>>()) {
    final comment = FeedComment.fromJson(row);
    commentsByPost.putIfAbsent(comment.postId, () => []).add(comment);
  }

  return FeedInteractions(
    likedPostIds: likedPostIds,
    likeCounts: likeCounts,
    commentsByPost: commentsByPost,
  );
}

const _feedPostSelect =
    '*, user:users!user_id(id, username, full_name, avatar_url), '
    'operator:operators!operator_id(id, name, slug), '
    'site:dive_sites(name, slug)';

/// Likes and comments for the posts currently on the feed.
final feedInteractionsProvider =
    FutureProvider<FeedInteractions>((ref) async {
  final posts = await ref.watch(socialFeedProvider.future);
  final ids = posts
      .map((p) => p['id'])
      .whereType<String>()
      .toList(growable: false);
  return loadFeedInteractions(ref, ids);
});

/// One post by id, for its permalink (`/feed/post/:id`). Null when it is gone.
final feedPostProvider =
    FutureProvider.family<Map<String, dynamic>?, String>((ref, id) async {
  final client = ref.watch(supabaseClientProvider);
  final row = await client
      .from('social_feed_posts')
      .select(_feedPostSelect)
      .eq('id', id)
      .maybeSingle();
  return row == null ? null : Map<String, dynamic>.from(row as Map);
});

/// Likes and comments for one post, for the permalink screen.
final feedPostInteractionsProvider =
    FutureProvider.family<FeedInteractions, String>(
  (ref, id) => loadFeedInteractions(ref, [id]),
);

final feedRepositoryProvider = Provider<FeedRepository>(
  (ref) => FeedRepository(ref),
);

/// One top-level comment with its direct replies, for rendering.
class FeedThread {
  const FeedThread({required this.comment, required this.replies});

  final FeedComment comment;
  final List<FeedComment> replies;
}

/// Groups comments into top-level threads. A reply whose parent is itself a
/// reply is attached to the top-level ancestor, so the UI only ever draws one
/// level of indentation.
List<FeedThread> buildFeedThreads(List<FeedComment> comments) {
  final byId = {for (final c in comments) c.id: c};
  final threads = <FeedThread>[];
  final index = <String, int>{};

  for (final c in comments.where((c) => c.parentId == null)) {
    index[c.id] = threads.length;
    threads.add(FeedThread(comment: c, replies: []));
  }

  for (final c in comments.where((c) => c.parentId != null)) {
    var rootId = c.parentId!;
    // Walk up to the top-level ancestor; guard against a malformed cycle.
    var hops = 0;
    while (byId[rootId]?.parentId != null && hops < 10) {
      rootId = byId[rootId]!.parentId!;
      hops++;
    }
    final at = index[rootId];
    if (at != null) {
      threads[at].replies.add(c);
    } else {
      // Orphaned reply (parent deleted): show it as its own thread.
      index[c.id] = threads.length;
      threads.add(FeedThread(comment: c, replies: []));
    }
  }
  return threads;
}

/// Writes for the feed. Each mutation refreshes the two read providers so the
/// counts on screen stay truthful.
class FeedRepository {
  FeedRepository(this._ref);

  final Ref _ref;

  SupabaseClient get _client => _ref.read(supabaseClientProvider);

  void _refresh() {
    _ref.invalidate(feedInteractionsProvider);
  }

  Future<void> setLiked(String postId, bool liked) async {
    final user = _ref.read(currentUserProvider);
    if (user == null) return;
    if (liked) {
      await _client
          .from('feed_post_likes')
          .upsert({'post_id': postId, 'user_id': user.id});
    } else {
      await _client
          .from('feed_post_likes')
          .delete()
          .eq('post_id', postId)
          .eq('user_id', user.id);
    }
    _refresh();
  }

  Future<void> addComment({
    required String postId,
    required String body,
    String? parentId,
  }) async {
    final user = _ref.read(currentUserProvider);
    if (user == null) return;
    await _client.from('feed_post_comments').insert({
      'post_id': postId,
      'user_id': user.id,
      'parent_id': parentId,
      'body': body.trim(),
    });
    _refresh();
  }

  Future<void> deleteComment(String commentId) async {
    await _client.from('feed_post_comments').delete().eq('id', commentId);
    _refresh();
  }

  Future<void> createPost({
    required String body,
    String? photoUrl,
    String? diveSiteId,
    String? diveLogId,
    String? operatorId,
  }) async {
    final user = _ref.read(currentUserProvider);
    if (user == null) return;
    await _client.from('social_feed_posts').insert({
      'user_id': user.id,
      'body': body.trim(),
      'photo_url': photoUrl,
      'dive_site_id': diveSiteId,
      'dive_log_id': diveLogId,
      'operator_id': operatorId,
    });
    _ref.invalidate(socialFeedProvider);
    if (operatorId != null) {
      _ref.invalidate(operatorFeedProvider(operatorId));
    }
  }

  Future<void> deletePost(String postId) async {
    await _client.from('social_feed_posts').delete().eq('id', postId);
    _ref.invalidate(socialFeedProvider);
  }
}
