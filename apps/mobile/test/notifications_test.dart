import 'package:benthyo/features/social/notifications_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads an actor and the post body out of an inbox row', () {
    final n = AppNotification.fromJson({
      'id': 'n1',
      'type': 'mention',
      'created_at': '2026-11-23T10:00:00Z',
      'read_at': null,
      'post_id': 'p1',
      'comment_id': null,
      'actor': {'username': 'bruno', 'full_name': 'Bruno Rossi'},
      'post': {'body': 'Calm morning, hello @anna'},
    });

    expect(n.type, 'mention');
    expect(n.isUnread, isTrue);
    expect(n.actor, 'Bruno Rossi');
    expect(n.postBody, 'Calm morning, hello @anna');
    expect(n.sentence, 'Bruno Rossi mentioned you');
  });

  test('falls back to the handle when there is no name', () {
    final n = AppNotification.fromJson({
      'id': 'n2',
      'type': 'follow',
      'actor': {'username': 'bruno', 'full_name': '  '},
    });

    expect(n.actor, '@bruno');
    expect(n.sentence, '@bruno started following you');
  });

  test('a review notice names the queue and the outcome, not the moderator', () {
    final n = AppNotification.fromJson({
      'id': 'n4',
      'type': 'review',
      'subject_kind': 'claim',
      'subject_status': 'rejected',
      'actor': {'username': 'mod', 'full_name': 'A Moderator'},
    });

    expect(n.sentence, 'Your dive centre claim was declined');
  });

  test('a read row is not unread and an odd type still reads', () {
    final n = AppNotification.fromJson({
      'id': 'n3',
      'type': 'like',
      'read_at': '2026-11-23T10:00:00Z',
      'actor': {'username': 'bruno'},
    });

    expect(n.isUnread, isFalse);
    expect(n.sentence, '@bruno liked your post');
  });
}
