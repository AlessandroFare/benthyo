import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/dive_log.dart';
import 'sync_manager.dart';

/// Last successful dive-log list per user, so the logbook still opens at sea.
class DiveLogCache {
  static String _key(String userId) => 'dive_log_cache_$userId';

  static Future<void> write(
    String userId,
    List<Map<String, dynamic>> rows,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(userId), jsonEncode(rows));
  }

  static Future<List<Map<String, dynamic>>> read(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(userId));
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded.whereType<Map<String, dynamic>>().toList();
    } catch (_) {
      return const []; // a corrupt cache should not break the logbook
    }
  }
}

/// Cached server rows with the offline queue applied: queued inserts appear,
/// queued updates replace the row, queued deletes disappear. Rows that fail
/// to parse are skipped instead of taking the whole list down.
List<DiveLog> mergeCachedDiveLogs(
  List<Map<String, dynamic>> cached,
  List<SyncQueueItem> pending,
) {
  final byId = <String, Map<String, dynamic>>{
    for (final row in cached)
      if (row['id'] is String) row['id'] as String: row,
  };

  for (final item in pending) {
    if (item.type != SyncEntityType.diveLog) continue;
    final id = item.payload['id'];
    if (id is! String) continue;
    final stamp = item.createdAt.toIso8601String();
    switch (item.operation) {
      case SyncOperationType.delete:
        byId.remove(id);
      case SyncOperationType.insert:
        byId[id] = {
          ...item.payload,
          'synced_at': null,
          'created_at': stamp,
          'updated_at': stamp,
        };
      case SyncOperationType.update:
        final existing = byId[id];
        byId[id] = {
          ...?existing,
          ...item.payload,
          // The edit is not on the server yet, so the badge must stay on.
          'synced_at': null,
          'created_at': existing?['created_at'] ?? stamp,
          'updated_at': stamp,
        };
    }
  }

  final logs = <DiveLog>[];
  for (final row in byId.values) {
    try {
      logs.add(DiveLog.fromJson(row));
    } catch (_) {
      // skip a row this build cannot parse
    }
  }
  logs.sort((a, b) => b.diveDate.compareTo(a.diveDate));
  return logs;
}
