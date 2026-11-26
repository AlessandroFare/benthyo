import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dive_logs/dive_logs_providers.dart';
import 'messages_screen.dart' show conversationsProvider;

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
