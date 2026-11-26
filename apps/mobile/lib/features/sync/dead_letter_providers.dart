import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/offline/sync_manager.dart';
import '../../core/supabase/supabase_client.dart';

/// Riverpod providers for the **dead-letter** portion of the sync
/// queue. The active queue state lives next to the [SyncManager] in
/// `core/supabase/supabase_client.dart`; this file owns the failed /
/// parked items surfaced on the Settings screen.

/// Parked (failed-permanently) sync items. Refreshed on demand via
/// [DeadLetterNotifier.refresh].
final deadLetterProvider = StateNotifierProvider<DeadLetterNotifier,
    List<SyncQueueItem>>((ref) {
  return DeadLetterNotifier(ref);
});

class DeadLetterNotifier extends StateNotifier<List<SyncQueueItem>> {
  DeadLetterNotifier(this._ref) : super(const []) {
    refresh();
  }

  final Ref _ref;

  Future<void> refresh() async {
    try {
      final items = await _ref.read(syncManagerProvider).deadLetterItems();
      if (mounted) state = items;
    } catch (err) {
      debugPrint('deadLetter refresh failed: $err');
    }
  }

  /// Retry a single parked item: move it back into the active queue,
  /// drain, then refresh the list.
  Future<bool> retry(SyncQueueItem item) async {
    try {
      await _ref.read(syncManagerProvider).retryDeadLetter(item.id);
      await refresh();
      return true;
    } catch (err) {
      debugPrint('deadLetter retry failed for ${item.id}: $err');
      return false;
    }
  }

  Future<void> dismiss(SyncQueueItem item) async {
    try {
      await _ref.read(syncManagerProvider).dismissDeadLetter(item.id);
    } catch (err) {
      debugPrint('deadLetter dismiss failed for ${item.id}: $err');
    }
    if (mounted) {
      state = state.where((i) => i.id != item.id).toList();
    }
  }

  Future<void> retryAll() async {
    try {
      await _ref.read(syncManagerProvider).retryAllDeadLetters();
    } catch (err) {
      debugPrint('deadLetter retryAll failed: $err');
    }
    await refresh();
  }

  Future<void> dismissAll() async {
    final manager = _ref.read(syncManagerProvider);
    for (final item in state) {
      try {
        await manager.dismissDeadLetter(item.id);
      } catch (err) {
        debugPrint('deadLetter dismissAll failed for ${item.id}: $err');
      }
    }
    if (mounted) state = const [];
  }
}