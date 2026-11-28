import 'package:supabase_flutter/supabase_flutter.dart';

/// Buddy conversations are keyed on the ordered pair of participants, and there
/// is no UPDATE policy on the row, so a conversation is found and then inserted
/// rather than upserted (an upsert needs UPDATE rights on conflict).
Future<String> openConversation(
  SupabaseClient client,
  String me,
  String other, {
  String? existingId,
}) async {
  if (existingId != null) return existingId;

  final a = me.compareTo(other) < 0 ? me : other;
  final b = me.compareTo(other) < 0 ? other : me;

  final row = await client
      .from('buddy_conversations')
      .select('id')
      .eq('participant_a', a)
      .eq('participant_b', b)
      .maybeSingle();
  if (row != null) return row['id'] as String;

  final inserted = await client
      .from('buddy_conversations')
      .insert({'participant_a': a, 'participant_b': b})
      .select('id')
      .single();
  return inserted['id'] as String;
}

/// A diver <-> dive centre thread. Same table as buddy DMs, tagged with
/// operator_id and with participant_b NULL (the centre side is whichever staff
/// member of that operator answers). One thread per diver per centre.
Future<String> openOperatorConversation(
  SupabaseClient client,
  String me,
  String operatorId,
) async {
  final row = await client
      .from('buddy_conversations')
      .select('id')
      .eq('operator_id', operatorId)
      .eq('participant_a', me)
      .maybeSingle();
  if (row != null) return row['id'] as String;

  final inserted = await client
      .from('buddy_conversations')
      .insert({'participant_a': me, 'operator_id': operatorId})
      .select('id')
      .single();
  return inserted['id'] as String;
}

Future<void> sendBuddyMessage(
  SupabaseClient client, {
  required String conversationId,
  required String senderId,
  required String body,
}) {
  return client.from('buddy_messages').insert({
    'conversation_id': conversationId,
    'sender_id': senderId,
    'body': body,
  });
}
