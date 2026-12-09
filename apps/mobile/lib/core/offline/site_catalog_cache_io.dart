import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// On-disk copy of the dive-site catalogue, for mobile and desktop.
///
/// The chart loads every point in one answer, so a single file restores the
/// whole map; each site a diver opens or saves is kept in one id -> row map, so
/// the detail and the briefing still read with no signal. Both are gzipped
/// under the app support directory. Reads are best-effort: a missing or corrupt
/// file returns null and the caller falls back to the network.
class SiteCatalogCache {
  SiteCatalogCache._();

  /// Rows kept before the oldest are dropped: a full dive trip, with room left.
  static const _maxRows = 2000;
  static Directory? _dir;

  static Future<Directory?> _dirOrNull() async {
    if (_dir != null) return _dir;
    try {
      final base = await getApplicationSupportDirectory();
      final dir = Directory('${base.path}/site_catalog');
      if (!await dir.exists()) await dir.create(recursive: true);
      return _dir = dir;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> _read(String name) async {
    final dir = await _dirOrNull();
    if (dir == null) return null;
    try {
      final file = File('${dir.path}/$name');
      if (!await file.exists()) return null;
      final decoded =
          jsonDecode(utf8.decode(gzip.decode(await file.readAsBytes())));
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _write(String name, Map<String, dynamic> value) async {
    final dir = await _dirOrNull();
    if (dir == null) return;
    try {
      await File('${dir.path}/$name')
          .writeAsBytes(gzip.encode(utf8.encode(jsonEncode(value))));
    } catch (_) {
      // A full or read-only disk must never break the live read.
    }
  }

  // ------------------------------------------------------------- map chart

  /// The last chart answer for a filter set, so the map paints before the
  /// network and re-downloads only when the catalogue version changed.
  static Future<Map<String, dynamic>?> readMapPoints(String key) async {
    final all = await _read('map_points.json.gz');
    if (all == null || all['key'] != key) return null;
    final answer = all['answer'];
    return answer is Map<String, dynamic> ? answer : null;
  }

  static Future<void> saveMapPoints(String key, Map<String, dynamic> answer) =>
      _write('map_points.json.gz', {'key': key, 'answer': answer});

  // ------------------------------------------------------------- site rows

  static Future<Map<String, dynamic>?> readSite(String id) async =>
      (await _read('site_rows.json.gz'))?[id] as Map<String, dynamic>?;

  static Future<List<Map<String, dynamic>>> readSites(List<String> ids) async {
    final all = await _read('site_rows.json.gz');
    if (all == null) return const [];
    final out = <Map<String, dynamic>>[];
    for (final id in ids) {
      final row = all[id];
      if (row is Map<String, dynamic>) out.add(row);
    }
    return out;
  }

  static Future<void> saveSites(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    final all = await _read('site_rows.json.gz') ?? <String, dynamic>{};
    for (final row in rows) {
      final id = row['id'];
      if (id is String) all[id] = row;
    }
    _trimOldest(all);
    await _write('site_rows.json.gz', all);
  }

  // ------------------------------------------------------------- briefings

  static Future<Map<String, dynamic>?> readBriefing(String siteId) async =>
      (await _read('briefings.json.gz'))?[siteId] as Map<String, dynamic>?;

  static Future<void> saveBriefing(
    String siteId,
    Map<String, dynamic> data,
  ) async {
    final all = await _read('briefings.json.gz') ?? <String, dynamic>{};
    all[siteId] = data;
    _trimOldest(all);
    await _write('briefings.json.gz', all);
  }

  /// A decoded JSON object keeps insertion order, so the first keys are the
  /// oldest.
  static void _trimOldest(Map<String, dynamic> all) {
    while (all.length > _maxRows) {
      all.remove(all.keys.first);
    }
  }

  /// Wipes the cache. Called on sign-out so nothing outlives the session.
  static Future<void> clear() async {
    final dir = await _dirOrNull();
    if (dir == null) return;
    try {
      await dir.delete(recursive: true);
      _dir = null;
    } catch (_) {
      // Best effort: a locked file must not block sign-out.
    }
  }
}
