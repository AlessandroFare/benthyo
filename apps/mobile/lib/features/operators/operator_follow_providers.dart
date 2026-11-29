import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/supabase_client.dart';

/// Follower count and whether this diver follows a centre. Read straight from
/// Supabase so a centre page opens even while the API is asleep.
final operatorFollowStateProvider =
    FutureProvider.family<({int followers, bool following}), String>(
        (ref, operatorId) async {
  final client = ref.watch(supabaseClientProvider);
  final me = client.auth.currentUser?.id;

  final count = await client
      .rpc<dynamic>('operator_follower_count', params: {'p_operator_id': operatorId});

  var following = false;
  if (me != null) {
    final row = await client
        .from('operator_follows')
        .select('operator_id')
        .eq('operator_id', operatorId)
        .eq('user_id', me)
        .maybeSingle();
    following = row != null;
  }

  return (
    followers: (count as num?)?.toInt() ?? 0,
    following: following,
  );
});

Future<void> setOperatorFollowing(String operatorId, bool following) async {
  final client = supabase;
  final me = client.auth.currentUser?.id;
  if (me == null) throw StateError('Sign in to follow a dive centre');

  if (following) {
    await client.from('operator_follows').upsert({
      'operator_id': operatorId,
      'user_id': me,
    });
  } else {
    await client
        .from('operator_follows')
        .delete()
        .eq('operator_id', operatorId)
        .eq('user_id', me);
  }
}