import 'package:flutter_test/flutter_test.dart';

import 'package:benthyo/core/offline/dive_log_cache.dart';
import 'package:benthyo/core/offline/sync_manager.dart';

Map<String, dynamic> _row({
  required String id,
  required String date,
  double depth = 20,
  String? notes,
}) =>
    {
      'id': id,
      'user_id': 'user-1',
      'dive_site_id': null,
      'operator_id': null,
      'dive_date': date,
      'max_depth_m': depth,
      'duration_min': 40,
      'gas_mix': 'air',
      'notes': notes,
      'synced_at': '2024-06-01T10:00:00.000',
      'created_at': '2024-06-01T10:00:00.000',
      'updated_at': '2024-06-01T10:00:00.000',
    };

SyncQueueItem _item({
  required SyncOperationType operation,
  required String id,
  Map<String, dynamic>? payload,
  SyncEntityType type = SyncEntityType.diveLog,
}) =>
    SyncQueueItem(
      id: 'queue-$id-${operation.name}',
      type: type,
      operation: operation,
      tableName: 'dive_logs',
      payload: payload ?? _row(id: id, date: '2024-06-02'),
      createdAt: DateTime(2024, 6, 2, 12),
    );

void main() {
  group('mergeCachedDiveLogs', () {
    test('shows queued inserts as pending', () {
      final logs = mergeCachedDiveLogs(
        [_row(id: 'a', date: '2024-06-01')],
        [_item(operation: SyncOperationType.insert, id: 'b')],
      );

      expect(logs.map((log) => log.id), ['b', 'a']);
      expect(logs.first.syncedAt, isNull);
      expect(logs.last.syncedAt, isNotNull);
    });

    test('queued updates override the cached row and stay pending', () {
      final logs = mergeCachedDiveLogs(
        [_row(id: 'a', date: '2024-06-01', notes: 'old')],
        [
          _item(
            operation: SyncOperationType.update,
            id: 'a',
            payload: _row(id: 'a', date: '2024-06-01', notes: 'new'),
          ),
        ],
      );

      expect(logs, hasLength(1));
      expect(logs.single.notes, 'new');
      expect(logs.single.syncedAt, isNull);
    });

    test('queued deletes disappear even while offline', () {
      final logs = mergeCachedDiveLogs(
        [_row(id: 'a', date: '2024-06-01'), _row(id: 'b', date: '2024-06-02')],
        [
          _item(
            operation: SyncOperationType.delete,
            id: 'a',
            payload: {'id': 'a'},
          ),
        ],
      );

      expect(logs.map((log) => log.id), ['b']);
    });

    test('ignores sightings in the same queue', () {
      final logs = mergeCachedDiveLogs(
        const [],
        [
          _item(
            operation: SyncOperationType.insert,
            id: 's',
            type: SyncEntityType.sighting,
            payload: {'id': 's'},
          ),
        ],
      );

      expect(logs, isEmpty);
    });
  });
}
