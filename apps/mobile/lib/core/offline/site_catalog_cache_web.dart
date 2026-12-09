import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Web copy of [SiteCatalogCache], in IndexedDB.
///
/// IndexedDB rather than a simple key-value store: the chart answer is ~5 MB
/// of JSON and the key-value store stops at about 5 MB per origin. Values are
/// stored as JSON strings, one record per cache file, so the shape matches the
/// disk cache.
/// Reads and writes are best effort: private mode, a blocked store or a full
/// quota returns null and the caller falls back to the network.
class SiteCatalogCache {
  SiteCatalogCache._();

  static const _dbName = 'benthyo_catalog';
  static const _store = 'kv';
  static const _maxRows = 2000;

  static web.IDBDatabase? _db;

  // ------------------------------------------------------------ IndexedDB

  static Future<web.IDBDatabase> _open() {
    final existing = _db;
    if (existing != null) return Future.value(existing);
    final completer = Completer<web.IDBDatabase>();
    try {
      final request = web.window.indexedDB.open(_dbName, 1);
      request.onupgradeneeded = ((web.Event _) {
        final db = request.result as web.IDBDatabase;
        if (!db.objectStoreNames.contains(_store)) {
          db.createObjectStore(_store);
        }
      }).toJS;
      request.onsuccess = ((web.Event _) {
        final db = request.result as web.IDBDatabase;
        _db = db;
        if (!completer.isCompleted) completer.complete(db);
      }).toJS;
      request.onerror = ((web.Event _) {
        if (!completer.isCompleted) {
          completer.completeError(StateError('indexedDB unavailable'));
        }
      }).toJS;
    } catch (error, stack) {
      return Future.error(error, stack);
    }
    return completer.future;
  }

  static Future<JSAny?> _request(web.IDBRequest request) {
    final completer = Completer<JSAny?>();
    request.onsuccess = ((web.Event _) {
      if (!completer.isCompleted) completer.complete(request.result);
    }).toJS;
    request.onerror = ((web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('indexedDB request failed'));
      }
    }).toJS;
    return completer.future;
  }

  static Future<void> _commit(web.IDBTransaction tx) {
    final completer = Completer<void>();
    void fail(web.Event _) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('indexedDB transaction failed'));
      }
    }

    tx.oncomplete = ((web.Event _) {
      if (!completer.isCompleted) completer.complete();
    }).toJS;
    tx.onerror = fail.toJS;
    tx.onabort = fail.toJS;
    return completer.future;
  }

  static Future<String?> _read(String key) async {
    try {
      final db = await _open();
      final tx = db.transaction(_store.toJS, 'readonly');
      final value = await _request(tx.objectStore(_store).get(key.toJS));
      if (value == null || !value.isA<JSString>()) return null;
      return (value as JSString).toDart;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _write(String key, String value) async {
    try {
      final db = await _open();
      final tx = db.transaction(_store.toJS, 'readwrite');
      tx.objectStore(_store).put(value.toJS, key.toJS);
      await _commit(tx);
    } catch (_) {
      // A full or blocked store must never break the live read.
    }
  }

  static Future<Map<String, dynamic>?> _readJson(String key) async {
    final raw = await _read(key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _writeJson(String key, Map<String, dynamic> value) =>
      _write(key, jsonEncode(value));

  // ------------------------------------------------------------- map chart

  /// The last chart answer for [key], so the map paints before the network.
  static Future<Map<String, dynamic>?> readMapPoints(String key) async {
    final all = await _readJson('map_points');
    if (all == null || all['key'] != key) return null;
    final answer = all['answer'];
    return answer is Map<String, dynamic> ? answer : null;
  }

  static Future<void> saveMapPoints(String key, Map<String, dynamic> answer) =>
      _writeJson('map_points', {'key': key, 'answer': answer});

  // ------------------------------------------------------------- site rows

  static Future<Map<String, dynamic>?> readSite(String id) async =>
      (await _readJson('site_rows'))?[id] as Map<String, dynamic>?;

  static Future<List<Map<String, dynamic>>> readSites(List<String> ids) async {
    final all = await _readJson('site_rows');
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
    final all = await _readJson('site_rows') ?? <String, dynamic>{};
    for (final row in rows) {
      final id = row['id'];
      if (id is String) all[id] = row;
    }
    _trimOldest(all);
    await _writeJson('site_rows', all);
  }

  // ------------------------------------------------------------- briefings

  static Future<Map<String, dynamic>?> readBriefing(String siteId) async =>
      (await _readJson('briefings'))?[siteId] as Map<String, dynamic>?;

  static Future<void> saveBriefing(
    String siteId,
    Map<String, dynamic> data,
  ) async {
    final all = await _readJson('briefings') ?? <String, dynamic>{};
    all[siteId] = data;
    _trimOldest(all);
    await _writeJson('briefings', all);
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
    try {
      final db = await _open();
      final tx = db.transaction(_store.toJS, 'readwrite');
      tx.objectStore(_store).clear();
      await _commit(tx);
    } catch (_) {
      // Best effort: a blocked store must not block sign-out.
    }
  }
}
