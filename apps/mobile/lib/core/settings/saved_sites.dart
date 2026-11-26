import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Dive sites the diver bookmarked. Local-only by design: saving works
/// offline and needs no account round-trip.
class SavedSitesNotifier extends StateNotifier<Set<String>> {
  SavedSitesNotifier() : super(const {}) {
    _load();
  }

  static const _prefKey = 'saved_site_ids';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = (prefs.getStringList(_prefKey) ?? const []).toSet();
  }

  Future<void> toggle(String siteId) async {
    final next = {...state};
    if (!next.remove(siteId)) next.add(siteId);
    state = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefKey, next.toList());
  }
}

final savedSitesProvider =
    StateNotifierProvider<SavedSitesNotifier, Set<String>>(
  (ref) => SavedSitesNotifier(),
);
