import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/offline/guest_dive_drafts.dart';
import '../../core/supabase/supabase_client.dart';
import 'dive_logs_providers.dart';

/// Claims the dives a visitor logged before signing up.
///
/// Watched once at the app root: on the first sign-in every draft on this
/// device is inserted for the new account and the offline queue is drained,
/// so the logbook the diver lands on already holds their dive.
final guestDraftAdopterProvider = Provider<void>((ref) {
  ref.listen(currentUserProvider, (prev, next) {
    if (prev != null || next == null) return;
    unawaited(_adopt(ref, next.id));
  });
  // A draft can outlive the tab: when this launch already carries a session,
  // claim on first build instead of waiting for a sign-in transition.
  final user = ref.read(currentUserProvider);
  if (user != null) unawaited(_adopt(ref, user.id));
});

Future<void> _adopt(Ref ref, String userId) async {
  final drafts = await GuestDiveDrafts.read();
  if (drafts.isEmpty) return;

  final repository = ref.read(diveLogsRepositoryProvider);
  final isOnline = await ref.read(isOnlineProvider.future);
  final claimed = <String>[];

  for (final draft in drafts) {
    try {
      await repository.adoptDraft(
        userId: userId,
        draft: draft,
        isOnline: isOnline,
      );
      final id = draft['id'];
      if (id is String) claimed.add(id);
    } catch (_) {
      // One draft the app cannot insert must not block the rest, or sign-in.
    }
  }

  await GuestDiveDrafts.remove(claimed);
  if (claimed.isEmpty) return;
  ref.read(syncEpochProvider.notifier).state++;
}
