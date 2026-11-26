import 'package:benthyo/features/social/feed_providers.dart';
import 'package:flutter_test/flutter_test.dart';

FeedComment _c(String id, {String? parent}) => FeedComment(
      id: id,
      postId: 'p1',
      parentId: parent,
      userId: 'u1',
      body: 'body $id',
      createdAt: DateTime(2026, 11, 23),
      authorName: 'Diver $id',
    );

void main() {
  test('nests direct replies under their top-level comment', () {
    final threads = buildFeedThreads([
      _c('a'),
      _c('b'),
      _c('a1', parent: 'a'),
      _c('a2', parent: 'a'),
    ]);

    expect(threads, hasLength(2));
    expect(threads.first.comment.id, 'a');
    expect(threads.first.replies.map((r) => r.id), ['a1', 'a2']);
    expect(threads[1].replies, isEmpty);
  });

  test('flattens a reply-to-a-reply onto the top-level ancestor', () {
    final threads = buildFeedThreads([
      _c('a'),
      _c('a1', parent: 'a'),
      _c('a1x', parent: 'a1'),
    ]);

    expect(threads, hasLength(1));
    expect(threads.single.replies.map((r) => r.id), ['a1', 'a1x']);
  });

  test('shows an orphaned reply as its own thread', () {
    final threads = buildFeedThreads([_c('orphan', parent: 'gone')]);
    expect(threads, hasLength(1));
    expect(threads.single.comment.id, 'orphan');
  });

  test('empty input gives no threads', () {
    expect(buildFeedThreads(const []), isEmpty);
  });
}
