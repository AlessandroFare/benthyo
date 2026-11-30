import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_client.dart';
import '../dive_logs/dive_logs_providers.dart';
import 'messages_screen.dart' show conversationsProvider;

/// The shortlist the diver saved themselves. It comes first in the buddy
/// chips, before the names inferred from history.
final savedBuddiesProvider = FutureProvider<List<String>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final me = client.auth.currentUser?.id;
  if (me == null) return const [];
  final rows = await client
      .from('diver_buddies')
      .select('name')
      .eq('user_id', me)
      .order('created_at');
  return [
    for (final row in rows as List)
      if ((row as Map)['name'] is String) row['name'] as String,
  ];
});

Future<void> saveBuddyName(String name) async {
  final client = Supabase.instance.client;
  final me = client.auth.currentUser?.id;
  if (me == null) return;
  await client
      .from('diver_buddies')
      .upsert({'user_id': me, 'name': name.trim()}, onConflict: 'user_id,name');
}

Future<void> forgetBuddyName(String name) async {
  final client = Supabase.instance.client;
  final me = client.auth.currentUser?.id;
  if (me == null) return;
  await client
      .from('diver_buddies')
      .delete()
      .eq('user_id', me)
      .eq('name', name.trim());
}

/// Divers this user dives with regularly: the names already used on their own
/// logs (most recent first) plus the partners of their buddy chats. The buddy
/// field offers these as one-tap chips instead of making them retype a name.
final regularBuddiesProvider = FutureProvider<List<String>>((ref) async {
  final names = <String>[];

  void add(String? raw) {
    final name = raw?.trim();
    if (name != null && name.isNotEmpty && !names.contains(name)) {
      names.add(name);
    }
  }

  try {
    for (final name in await ref.watch(savedBuddiesProvider.future)) {
      add(name);
    }
  } catch (_) {
    // Signed out or offline: the history below still suggests names.
  }
  try {
    for (final log in await ref.watch(diveLogsProvider.future)) {
      add(log.buddyName);
    }
  } catch (_) {
    // Offline with no cache: fall through to the chat partners.
  }
  try {
    for (final thread in await ref.watch(conversationsProvider.future)) {
      add(thread.title);
    }
  } catch (_) {
    // Chat unreachable: the log history alone is enough.
  }
  return names;
});
