import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Dives logged before there was an account.
///
/// A visitor may fill in the log form without signing up; the dive lands here
/// as a ready `dive_logs` payload that only lacks its owner. The first account
/// to sign in on this device claims the drafts, so nothing has to be retyped.
class GuestDiveDrafts {
  static const _key = 'guest_dive_drafts';

  static Future<List<Map<String, dynamic>>> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded.whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return const []; // a corrupt draft must not block sign-up
    }
  }

  static Future<void> add(Map<String, dynamic> draft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode([...await read(), draft]));
  }

  /// Drops the drafts that were successfully claimed, keeping any that failed
  /// so the next sign-in can try them again.
  static Future<void> remove(Iterable<String> ids) async {
    final claimed = ids.toSet();
    final keep = (await read())
        .where((draft) => !claimed.contains(draft['id']))
        .toList();
    final prefs = await SharedPreferences.getInstance();
    if (keep.isEmpty) {
      await prefs.remove(_key);
      return;
    }
    await prefs.setString(_key, jsonEncode(keep));
  }
}
