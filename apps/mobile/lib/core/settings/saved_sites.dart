import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../supabase/supabase_client.dart';

/// Dive sites the diver bookmarked. Signed in, the list is the diver's and
/// follows them to a new phone (`saved_sites`). Signed out, it stays on the
/// device in SharedPreferences so saving works without an account.
class SavedSitesNotifier extends StateNotifier<Set<String>> {
  SavedSitesNotifier() : super(const {}) {
    _load();
  }

  static const _prefKey = 'saved_site_ids';

  String? get _userId => supabase.auth.currentUser?.id;

  Future<void> _load() async {
    final me = _userId;
    if (me != null) {
      try {
        final rows = await supabase
            .from('saved_sites')
            .select('dive_site_id')
            .eq('user_id', me);
        state = {
          for (final row in (rows as List).cast<Map<String, dynamic>>())
            row['dive_site_id'] as String,
        };
        return;
      } catch (_) {
        // Offline: fall through to the device cache.
      }
    }
    final prefs = await SharedPreferences.getInstance();
    state = (prefs.getStringList(_prefKey) ?? const []).toSet();
  }

  /// Reload after sign-in/out so the list switches owner.
  Future<void> reload() => _load();

  Future<void> toggle(String siteId) async {
    final next = {...state};
    final adding = !next.remove(siteId);
    if (adding) next.add(siteId);
    state = next;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefKey, next.toList());

    final me = _userId;
    if (me == null) return;
    try {
      if (adding) {
        await supabase.from('saved_sites').upsert({
          'user_id': me,
          'dive_site_id': siteId,
        });
      } else {
        await supabase
            .from('saved_sites')
            .delete()
            .eq('user_id', me)
            .eq('dive_site_id', siteId);
      }
    } catch (_) {
      // The local list already has the change; the next load reconciles.
    }
  }
}

final savedSitesProvider =
    StateNotifierProvider<SavedSitesNotifier, Set<String>>(
  (ref) {
    final notifier = SavedSitesNotifier();
    ref.listen(currentUserProvider, (prev, next) {
      if (prev?.id != next?.id) notifier.reload();
    });
    return notifier;
  },
);