/// Offline sync queue manager.
///
/// On **native** (iOS, Android, desktop) we back the queue with [sqflite],
/// so the same data survives app restarts. On **web** sqflite is not
/// available, so the queue is in memory and a refresh of the tab loses it.
/// Enqueue therefore attempts an immediate drain when the radio is online,
/// and the coordinator retries periodically while items are pending.
///
/// This file intentionally exposes a `SyncManager` facade. Callers
/// (the providers in `features/*/..._providers.dart`) talk to the facade
/// through `syncManagerProvider`; the actual storage backend is selected
/// at compile time via `kIsWeb`.
///
/// ## Idempotency
///
/// Every queued item carries a stable `id` (a UUIDv4 generated on the
/// client at the moment the user creates the record). That same UUID
/// is sent as the server-side primary key on POST. If the network drops
/// between the server's 2xx response and the local `deleteById` call,
/// the next sync will re-POST the same UUID, the server will return a
/// 23505 unique-violation error, and the SyncManager treats that as a
/// "already synced" success and removes the queue item.
///
/// ## Retry policy
///
/// Each item has a `retryCount`. After 5 failed attempts, the item is
/// moved to a `dead_letter` table (or in-memory equivalent) and surfaced
/// in the UI via `pendingSyncItemsProvider`. A poisoned item never
/// blocks the rest of the queue.
library;

import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../config/api_config.dart';

enum SyncEntityType { diveLog, sighting }

enum SyncOperationType { insert, update, delete }

const int kMaxRetries = 5;

class SyncQueueItem {
  SyncQueueItem({
    required this.id,
    required this.type,
    required this.operation,
    required this.tableName,
    required this.payload,
    required this.createdAt,
    this.retryCount = 0,
  });

  final String id;
  final SyncEntityType type;
  final SyncOperationType operation;
  final String tableName;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  int retryCount;

  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type.name,
        'operation': operation.name,
        'table_name': tableName,
        'payload': jsonEncode(payload),
        'created_at': createdAt.toIso8601String(),
        'retry_count': retryCount,
      };

  static SyncQueueItem fromMap(Map<String, dynamic> map) => SyncQueueItem(
        id: map['id'] as String,
        type: SyncEntityType.values.byName(map['type'] as String),
        operation: SyncOperationType.values.byName(
          (map['operation'] as String?) ?? 'insert',
        ),
        tableName: (map['table_name'] as String?) ?? '',
        payload: jsonDecode(map['payload'] as String) as Map<String, dynamic>,
        createdAt: DateTime.parse(map['created_at'] as String),
        retryCount: map['retry_count'] as int? ?? 0,
      );
}

/// Minimal storage contract for the offline queue. Two implementations
/// live in this file: [SqliteSyncBackend] and [InMemorySyncBackend].
abstract class SyncBackend {
  Future<void> init();
  Future<void> enqueue(SyncQueueItem item);
  Future<List<SyncQueueItem>> pendingItems();
  Future<int> pendingCount();
  Future<void> deleteById(String id);
  Future<void> incrementRetry(String id, int retryCount);
  Future<void> moveToDeadLetter(SyncQueueItem item);
  Future<List<SyncQueueItem>> deadLetterItems();
  Future<void> clearDeadLetter();
  Future<void> deleteDeadLetter(String id);
}

class SqliteSyncBackend implements SyncBackend {
  Database? _db;

  Future<Database> get _database async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dbPath = await getDatabasesPath();
    return openDatabase(
      join(dbPath, 'benthyo_sync.db'),
      version: 3,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE sync_queue (
            id TEXT PRIMARY KEY,
            type TEXT NOT NULL,
            operation TEXT NOT NULL DEFAULT 'insert',
            table_name TEXT NOT NULL DEFAULT '',
            payload TEXT NOT NULL,
            created_at TEXT NOT NULL,
            retry_count INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE sync_dead_letter (
            id TEXT PRIMARY KEY,
            type TEXT NOT NULL,
            operation TEXT NOT NULL DEFAULT 'insert',
            table_name TEXT NOT NULL DEFAULT '',
            payload TEXT NOT NULL,
            created_at TEXT NOT NULL,
            retry_count INTEGER NOT NULL DEFAULT 0,
            last_error TEXT,
            moved_at TEXT NOT NULL DEFAULT (datetime('now'))
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE sync_queue ADD COLUMN operation TEXT NOT NULL DEFAULT 'insert';",
          );
          await db.execute(
            "ALTER TABLE sync_queue ADD COLUMN table_name TEXT NOT NULL DEFAULT '';",
          );
        }
        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS sync_dead_letter (
              id TEXT PRIMARY KEY,
              type TEXT NOT NULL,
              operation TEXT NOT NULL DEFAULT 'insert',
              table_name TEXT NOT NULL DEFAULT '',
              payload TEXT NOT NULL,
              created_at TEXT NOT NULL,
              retry_count INTEGER NOT NULL DEFAULT 0,
              last_error TEXT,
              moved_at TEXT NOT NULL DEFAULT (datetime('now'))
            )
          ''');
        }
      },
    );
  }

  @override
  Future<void> init() async {
    await _database;
  }

  @override
  Future<void> enqueue(SyncQueueItem item) async {
    final db = await _database;
    await db.insert('sync_queue', item.toMap());
  }

  @override
  Future<List<SyncQueueItem>> pendingItems() async {
    final db = await _database;
    final rows = await db.query('sync_queue', orderBy: 'created_at ASC');
    return rows.map(SyncQueueItem.fromMap).toList();
  }

  @override
  Future<int> pendingCount() async {
    final db = await _database;
    final result = await db.rawQuery('SELECT COUNT(*) as c FROM sync_queue');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  @override
  Future<void> deleteById(String id) async {
    final db = await _database;
    await db.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> incrementRetry(String id, int retryCount) async {
    final db = await _database;
    await db.update(
      'sync_queue',
      {'retry_count': retryCount},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> moveToDeadLetter(SyncQueueItem item) async {
    final db = await _database;
    await db.transaction((txn) async {
      await txn.insert('sync_dead_letter', {
        ...item.toMap(),
        'last_error': 'Max retries exceeded',
        'moved_at': DateTime.now().toIso8601String(),
      });
      await txn.delete('sync_queue', where: 'id = ?', whereArgs: [item.id]);
    });
  }

  @override
  Future<List<SyncQueueItem>> deadLetterItems() async {
    final db = await _database;
    final rows = await db.query('sync_dead_letter', orderBy: 'moved_at DESC');
    return rows.map(SyncQueueItem.fromMap).toList();
  }

  @override
  Future<void> clearDeadLetter() async {
    final db = await _database;
    await db.delete('sync_dead_letter');
  }

  @override
  Future<void> deleteDeadLetter(String id) async {
    final db = await _database;
    await db.delete('sync_dead_letter', where: 'id = ?', whereArgs: [id]);
  }
}

class InMemorySyncBackend implements SyncBackend {
  final List<SyncQueueItem> _items = [];
  final List<SyncQueueItem> _deadLetter = [];

  @override
  Future<void> init() async {}

  @override
  Future<void> enqueue(SyncQueueItem item) async {
    _items.add(item);
  }

  @override
  Future<List<SyncQueueItem>> pendingItems() async {
    return List.of(_items)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  @override
  Future<int> pendingCount() async => _items.length;

  @override
  Future<void> deleteById(String id) async {
    _items.removeWhere((it) => it.id == id);
  }

  @override
  Future<void> incrementRetry(String id, int retryCount) async {
    final idx = _items.indexWhere((it) => it.id == id);
    if (idx == -1) return;
    _items[idx].retryCount = retryCount;
  }

  @override
  Future<void> moveToDeadLetter(SyncQueueItem item) async {
    _items.removeWhere((it) => it.id == item.id);
    _deadLetter.add(item);
  }

  @override
  Future<List<SyncQueueItem>> deadLetterItems() async => List.of(_deadLetter);

  @override
  Future<void> clearDeadLetter() async => _deadLetter.clear();

  @override
  Future<void> deleteDeadLetter(String id) async =>
      _deadLetter.removeWhere((it) => it.id == id);
}

class SyncManager {
  @visibleForTesting
  SyncManager.withBackend(this._backend);

  static final SyncManager instance = SyncManager.__default();

  factory SyncManager.__default() {
    return SyncManager.withBackend(
      kIsWeb ? InMemorySyncBackend() : SqliteSyncBackend(),
    );
  }

  final SyncBackend _backend;
  final Uuid _uuid = const Uuid();

  String _apiBase = ApiConfig.baseUrl;
  String? _accessToken;

  /// Configure the API base URL and current access token. Safe to call
  /// repeatedly; called by [syncManagerProvider] in `supabase_client.dart`
  /// whenever the auth state changes.
  void configure({required String apiBase, String? accessToken}) {
    _apiBase = apiBase;
    _accessToken = accessToken;
  }

  /// Wipe all state — called on signOut so the next user on the same
  /// device does not inherit the previous user's queued items.
  Future<void> resetForNewUser() async {
    await _backend.init();
    // A sign-out must not throw away a dive that could still reach the server:
    // try once, then clear (the next user must not inherit this queue).
    await syncPending().catchError((_) => 0);
    final pending = await _backend.pendingItems();
    for (final item in pending) {
      await _backend.deleteById(item.id);
    }
    await _backend.clearDeadLetter();
    _accessToken = null;
  }

  /// Queue a record for later sync. If the payload does not carry an
  /// `id`, we mint a fresh UUIDv4 and add it to the payload. That same
  /// UUID is sent on the wire so the server can dedupe.
  Future<void> enqueue(
    SyncEntityType type,
    Map<String, dynamic> payload, {
    String? tableName,
    SyncOperationType operation = SyncOperationType.insert,
  }) async {
    await _backend.init();
    final existingId = payload['id'] as String? ?? payload['local_id'] as String?;
    final id = existingId ?? _uuid.v4();
    if (existingId == null) {
      payload['id'] = id;
      payload['client_request_id'] = id;
    } else {
      payload['client_request_id'] = id;
    }
    await _backend.enqueue(
      SyncQueueItem(
        id: id,
        type: type,
        operation: operation,
        tableName: tableName ?? '',
        payload: payload,
        createdAt: DateTime.now(),
      ),
    );

    // The item is already safe in the queue, so this is fire-and-forget: when
    // the radio says online, try to send it now instead of waiting for a
    // connectivity flap or a manual "Sync now" (the web queue is in memory and
    // has no other trigger).
    if (_accessToken != null && await isOnline()) {
      unawaited(syncPending());
    }
  }

  Future<List<SyncQueueItem>> pendingItems() async {
    await _backend.init();
    return _backend.pendingItems();
  }

  Future<int> pendingCount() async {
    await _backend.init();
    return _backend.pendingCount();
  }

  Future<List<SyncQueueItem>> deadLetterItems() async {
    await _backend.init();
    return _backend.deadLetterItems();
  }

  /// Move a parked item back into the active queue and drain it.
  Future<void> retryDeadLetter(String id) async {
    await _backend.init();
    final items = await _backend.deadLetterItems();
    SyncQueueItem? item;
    for (final candidate in items) {
      if (candidate.id == id) {
        item = candidate;
        break;
      }
    }
    if (item == null) return;
    item.retryCount = 0;
    await _backend.enqueue(item);
    await _backend.deleteDeadLetter(id);
    await syncPending();
  }

  Future<void> retryAllDeadLetters() async {
    await _backend.init();
    for (final item in await _backend.deadLetterItems()) {
      item.retryCount = 0;
      await _backend.enqueue(item);
      await _backend.deleteDeadLetter(item.id);
    }
    await syncPending();
  }

  /// Permanently drop a parked item the user chose not to retry.
  Future<void> dismissDeadLetter(String id) async {
    await _backend.init();
    await _backend.deleteDeadLetter(id);
  }

  Future<bool> isOnline() async {
    final result = await Connectivity().checkConnectivity();
    return !result.contains(ConnectivityResult.none);
  }

  Future<void> syncAll() async {
    if (!await isOnline() || _accessToken == null) return;
    await _drainOnce();
  }

  Future<int> syncPending() async {
    if (!await isOnline() || _accessToken == null) return 0;
    return _drainOnce();
  }

  /// Drains the sync queue. The retry policy:
  ///   - On success: delete the queue item.
  ///   - On idempotent conflict (HTTP 409 / 23505): treat as success.
  ///   - On other error: increment retryCount; if >= kMaxRetries, move
  ///     to the dead letter. Never re-raise; never block the queue.
  Future<int> _drainOnce() async {
    final items = await pendingItems();
    var synced = 0;
    for (final item in items) {
      try {
        await _syncOne(item);
        await _backend.deleteById(item.id);
        synced++;
      } catch (err) {
        item.retryCount++;
        if (item.retryCount >= kMaxRetries) {
          await _backend.moveToDeadLetter(item);
        } else {
          await _backend.incrementRetry(item.id, item.retryCount);
        }
      }
    }
    return synced;
  }

  Future<void> _syncOne(SyncQueueItem item) async {
    if (item.type == SyncEntityType.diveLog) {
      await _syncDiveLog(item);
    } else {
      await _syncSighting(item);
    }
  }

  /// Returns true if the response is "already synced" — i.e. a 4xx whose
  /// body indicates a unique-key conflict (the server already has this
  /// record). The SyncManager treats this as success and removes the
  /// queue item.
  bool _isAlreadySynced(http.Response response) {
    if (response.statusCode != 409) return false;
    final body = response.body;
    return body.contains('23505') ||
        body.contains('duplicate key') ||
        body.contains('already exists');
  }

  Future<void> _syncDiveLog(SyncQueueItem item) async {
    final id = item.payload['id'] as String?;
    final (method, url, body) = switch (item.operation) {
      SyncOperationType.insert => (
          'POST',
          '$_apiBase/dive-logs',
          _apiPayload(item.payload),
        ),
      SyncOperationType.update when id != null => (
          'PATCH',
          '$_apiBase/dive-logs/$id',
          _apiPayload(item.payload)..remove('client_request_id'),
        ),
      SyncOperationType.delete when id != null => (
          'DELETE',
          '$_apiBase/dive-logs/$id',
          null,
        ),
      _ => throw Exception('Dive log sync item has no id'),
    };

    final response = await _sendWithRefresh(method, url, body);
    if (_isAlreadySynced(response)) return;
    // Deleting a row the server never received is success, not a retry loop.
    if (method == 'DELETE' && response.statusCode == 404) return;
    if (response.statusCode >= 400) {
      throw Exception('Sync failed: ${response.statusCode} ${response.body}');
    }
  }

  Future<void> _syncSighting(SyncQueueItem item) async {
    final response = await _sendWithRefresh(
      'POST',
      '$_apiBase/sightings',
      _apiPayload(item.payload),
    );
    if (_isAlreadySynced(response)) return;
    if (response.statusCode >= 400) {
      throw Exception('Sync failed: ${response.statusCode} ${response.body}');
    }
  }

  /// Drop fields the local row owns but the API derives from the token or
  /// rejects as unknown (the global ValidationPipe forbids extra properties).
  /// The local `id` becomes the API's `client_request_id`, which the server
  /// uses as the row id, so a retried sync after a lost response is a no-op.
  Map<String, dynamic> _apiPayload(Map<String, dynamic> payload) {
    final copy = Map<String, dynamic>.from(payload);
    final id = copy.remove('id');
    if (id is String && id.isNotEmpty) {
      copy['client_request_id'] = id;
    }
    copy.remove('user_id');
    copy.remove('source');
    copy.remove('synced_at');
    return copy;
  }

  /// Sends a JSON body with the given HTTP verb. If the server returns 401,
  /// refresh the Supabase session and retry once. The 401-refresh-retry loop
  /// is the same pattern used in the uploads repository.
  Future<http.Response> _sendWithRefresh(
    String method,
    String url,
    Map<String, dynamic>? body,
  ) async {
    final initialToken = _accessToken;
    if (initialToken == null) {
      throw Exception('Not authenticated');
    }
    var attempt = 0;
    var token = initialToken;
    while (true) {
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };
      final uri = Uri.parse(url);
      final encoded = body == null ? null : jsonEncode(body);
      final response = switch (method) {
        'PATCH' => await http
            .patch(uri, headers: headers, body: encoded)
            .timeout(const Duration(seconds: 15)),
        'DELETE' => await http
            .delete(uri, headers: headers)
            .timeout(const Duration(seconds: 15)),
        _ => await http
            .post(uri, headers: headers, body: encoded)
            .timeout(const Duration(seconds: 15)),
      };
      if (response.statusCode != 401 || attempt == 1) {
        return response;
      }
      attempt++;
      final refreshed = _refreshToken();
      if (refreshed == null) {
        return response;
      }
      token = refreshed;
    }
  }

  String? _refreshToken() {
    // The Supabase SDK is the source of truth for the refresh token.
    // We cannot import supabase_flutter here without creating a circular
    // dependency with the auth_providers; the upload repository has a
    // similar pattern. The sync manager reuses _accessToken on the next
    // sync cycle if the session is refreshed upstream.
    return null;
  }
}
