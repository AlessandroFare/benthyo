import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/dive_log.dart';
import '../../core/models/enums.dart';
import '../../core/models/training.dart';
import '../../core/offline/dive_log_cache.dart';
import '../../core/offline/postgrest_failure.dart';
import '../../core/offline/sync_manager.dart';
import '../../core/supabase/supabase_client.dart';

class DiveLogValidationResult {
  const DiveLogValidationResult({
    required this.isValid,
    this.errors = const {},
  });

  final bool isValid;
  final Map<String, String> errors;
}

DiveLogValidationResult validateDiveLogInput({
  required DateTime diveDate,
  required double maxDepthM,
  required int durationMin,
  double? avgDepthM,
  int? rating,
  double? tankStartBar,
  double? tankEndBar,
}) {
  final errors = <String, String>{};
  final today = DateTime.now();
  final diveDay = DateTime(diveDate.year, diveDate.month, diveDate.day);
  final todayDate = DateTime(today.year, today.month, today.day);

  if (diveDay.isAfter(todayDate)) {
    errors['dive_date'] = 'Dive date cannot be in the future';
  }
  if (maxDepthM <= 0) {
    errors['max_depth_m'] = 'Max depth must be greater than 0';
  }
  if (durationMin <= 0) {
    errors['duration_min'] = 'Duration must be greater than 0';
  }
  if (avgDepthM != null && avgDepthM > maxDepthM) {
    errors['avg_depth_m'] = 'Average depth cannot exceed max depth';
  }
  if (rating != null && (rating < 1 || rating > 5)) {
    errors['rating'] = 'Rating must be between 1 and 5';
  }
  if (tankStartBar != null && tankEndBar != null && tankEndBar > tankStartBar) {
    errors['tank_end_bar'] = 'End pressure cannot exceed start pressure';
  }

  return DiveLogValidationResult(
    isValid: errors.isEmpty,
    errors: errors,
  );
}

/// Strips time component so "today" comparisons work for quick-log flows.
DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// Surface air consumption (SAC/RMV) in litres per minute.
///
/// Gas used × tank size ÷ minutes ÷ ambient pressure. Needs an average depth:
/// max depth would overstate the rate. Null when the inputs cannot support it.
double? calculateSacLpm({
  required int durationMin,
  required double tankStartBar,
  required double tankEndBar,
  required double tankSizeL,
  required double avgDepthM,
}) {
  final used = tankStartBar - tankEndBar;
  if (used <= 0 || durationMin <= 0) return null;
  final ambientBar = 1 + avgDepthM / 10;
  return used * tankSizeL / durationMin / ambientBar;
}

class DiveLogCreateInput {
  const DiveLogCreateInput({
    required this.diveDate,
    required this.maxDepthM,
    required this.durationMin,
    this.diveSiteId,
    this.operatorId,
    this.diveNumber,
    this.diveType = DiveType.scuba,
    this.entryTime,
    this.exitTime,
    this.entryLat,
    this.entryLng,
    this.exitLat,
    this.exitLng,
    this.avgDepthM,
    this.waterTempSurfaceC,
    this.waterTempBottomC,
    this.visibilityM,
    this.currentStrength,
    this.surgeStrength,
    this.waterEntry,
    this.waterType,
    this.bodyOfWater,
    this.airTempC,
    this.sky,
    this.windStrength,
    this.swellM,
    this.suitType,
    this.weightKg,
    this.weightFeel,
    this.gearItemIds = const [],
    this.tankStartBar,
    this.tankEndBar,
    this.tankSizeL,
    this.cylinderMaterial,
    this.gasMix = GasMix.air,
    this.o2Pct,
    this.n2Pct,
    this.hePct,
    this.buddyName,
    this.notes,
    this.rating,
    this.logKind = LogKind.recreational,
    this.trainingCourseId,
    this.skills = const [],
    this.profileSamples = const [],
    this.importFingerprint,
    this.importSource,
  });

  final DateTime diveDate;
  final double maxDepthM;
  final int durationMin;
  final String? diveSiteId;
  final String? operatorId;
  final int? diveNumber;
  final DiveType diveType;
  final DateTime? entryTime;
  final DateTime? exitTime;
  final double? entryLat;
  final double? entryLng;
  final double? exitLat;
  final double? exitLng;
  final double? avgDepthM;
  final double? waterTempSurfaceC;
  final double? waterTempBottomC;
  final double? visibilityM;
  final CurrentStrength? currentStrength;
  final SurgeStrength? surgeStrength;
  final WaterEntry? waterEntry;
  final WaterType? waterType;
  final BodyOfWater? bodyOfWater;
  final double? airTempC;
  final SkyCondition? sky;
  final WindStrength? windStrength;
  final double? swellM;
  final SuitType? suitType;
  final double? weightKg;
  final WeightFeel? weightFeel;
  final List<String> gearItemIds;
  final double? tankStartBar;
  final double? tankEndBar;
  final double? tankSizeL;
  final CylinderMaterial? cylinderMaterial;
  final GasMix gasMix;
  final double? o2Pct;
  final double? n2Pct;
  final double? hePct;
  final String? buddyName;
  final String? notes;
  final int? rating;
  final LogKind logKind;
  final String? trainingCourseId;

  /// The training checklist ticked on the form. Written to `dive_log_skills`
  /// after the log row exists (see the create flow), not part of the row.
  final List<DiveLogSkillInput> skills;

  /// DB shape: `{t_sec, depth_m, temp_c?}`. Carried so an edit never wipes the
  /// dive computer's profile and so imports can store it.
  final List<Map<String, dynamic>> profileSamples;

  /// Set only on imported dives: a stable hash of the source row, so the same
  /// file imported twice does not double the logbook (unique index in
  /// migration 109).
  final String? importFingerprint;
  final String? importSource;

  /// [synced] is false for queued writes so the UI can show PENDING SYNC.
  Map<String, dynamic> toPayload(
    String userId,
    String id, {
    bool synced = true,
  }) =>
      {
        'id': id,
        'user_id': userId,
        'dive_site_id': diveSiteId,
        'operator_id': operatorId,
        'dive_date':
            '${diveDate.year.toString().padLeft(4, '0')}-${diveDate.month.toString().padLeft(2, '0')}-${diveDate.day.toString().padLeft(2, '0')}',
        'dive_number': diveNumber,
        'dive_type': diveType.dbValue,
        'entry_time': entryTime?.toIso8601String(),
        'exit_time': exitTime?.toIso8601String(),
        'entry_lat': entryLat,
        'entry_lng': entryLng,
        'exit_lat': exitLat,
        'exit_lng': exitLng,
        'max_depth_m': maxDepthM,
        'avg_depth_m': avgDepthM,
        'duration_min': durationMin,
        'water_temp_surface_c': waterTempSurfaceC,
        'water_temp_bottom_c': waterTempBottomC,
        'visibility_m': visibilityM,
        'current_strength': currentStrength?.dbValue,
        'surge_strength': surgeStrength?.dbValue,
        'water_entry': waterEntry?.dbValue,
        'water_type': waterType?.dbValue,
        'body_of_water': bodyOfWater?.dbValue,
        'air_temp_c': airTempC,
        'sky': sky?.dbValue,
        'wind_strength': windStrength?.dbValue,
        'swell_m': swellM,
        'suit_type': suitType?.dbValue,
        'weight_kg': weightKg,
        'weight_feel': weightFeel?.dbValue,
        'gear_item_ids': gearItemIds,
        'tank_start_bar': tankStartBar,
        'tank_end_bar': tankEndBar,
        'tank_size_l': tankSizeL,
        'cylinder_material': cylinderMaterial?.dbValue,
        'gas_mix': gasMix.dbValue,
        'o2_pct': o2Pct,
        'n2_pct': n2Pct,
        'he_pct': hePct,
        'buddy_name': buddyName,
        'notes': notes,
        'rating': rating,
        'log_kind': logKind.dbValue,
        'training_course_id': trainingCourseId,
        if (profileSamples.isNotEmpty) 'profile_samples': profileSamples,
        if (importFingerprint != null) 'import_fingerprint': importFingerprint,
        if (importSource != null) 'import_source': importSource,
        if (synced) 'synced_at': DateTime.now().toIso8601String(),
      };
}

/// Thrown when the logbook cannot reach the server and has nothing cached.
/// The message is shown to the diver as-is.
class OfflineLogbookException implements Exception {
  const OfflineLogbookException(this.message);

  final String message;

  @override
  String toString() => message;
}

class DiveLogsRepository {
  DiveLogsRepository(this._client, this._syncManager);

  final SupabaseClient _client;
  final SyncManager _syncManager;
  final _uuid = const Uuid();

  Future<List<DiveLog>> fetchForUser(String userId) async {
    if (!await _syncManager.isOnline()) return _offlineLogs(userId);
    try {
      final data = await _client
          .from('dive_logs')
          // Embed the site name so the logbook never falls back to a
          // placeholder for a site outside the capped client-side catalogue.
          .select('*, dive_sites(name)')
          .eq('user_id', userId)
          .order('dive_date', ascending: false);
      final rows = (data as List).cast<Map<String, dynamic>>();
      await DiveLogCache.write(userId, rows);
      return rows.map(DiveLog.fromJson).toList();
    } catch (_) {
      return _offlineLogs(userId);
    }
  }

  /// [userId] is null when a shared link is opened by a visitor; the offline
  /// cache is per diver, so there is nothing to fall back to then.
  Future<DiveLog?> fetchById(String id, String? userId) async {
    if (await _syncManager.isOnline()) {
      try {
        final data = await _client
            .from('dive_logs')
            .select('*, dive_sites(name)')
            .eq('id', id)
            .maybeSingle();
        if (data == null) return null;
        return DiveLog.fromJson(data);
      } catch (_) {
        // Fall through to the cache.
      }
    }
    if (userId == null) return null;
    for (final log in await _cachedAndPending(userId)) {
      if (log.id == id) return log;
    }
    throw const OfflineLogbookException(
      'Offline: this dive is not saved on this device yet',
    );
  }

  Future<List<DiveLog>> _offlineLogs(String userId) async {
    final logs = await _cachedAndPending(userId);
    // Never present an empty logbook as fact when the server is unreachable.
    if (logs.isEmpty) {
      throw const OfflineLogbookException(
        'Offline: no saved dives on this device yet',
      );
    }
    return logs;
  }

  Future<List<DiveLog>> _cachedAndPending(String userId) async {
    return mergeCachedDiveLogs(
      await DiveLogCache.read(userId),
      await _syncManager.pendingItems(),
    );
  }

  Future<DiveLog> create({
    required String userId,
    required DiveLogCreateInput input,
    required bool isOnline,
  }) {
    _validate(input);
    final id = _uuid.v4();
    return _insert(
      payload: input.toPayload(userId, id, synced: false),
      isOnline: isOnline,
    );
  }

  /// Inserts a dive that was logged before this device had an account. The
  /// draft is a ready `dive_logs` payload; only its owner is missing.
  Future<DiveLog> adoptDraft({
    required String userId,
    required Map<String, dynamic> draft,
    required bool isOnline,
  }) {
    final id = draft['id'];
    if (id is! String || id.isEmpty) {
      throw ArgumentError('A guest draft must carry its own id');
    }
    return _insert(payload: {...draft, 'user_id': userId}, isOnline: isOnline);
  }

  Future<DiveLog> _insert({
    required Map<String, dynamic> payload,
    required bool isOnline,
  }) async {
    if (isOnline) {
      try {
        // A row that reached the server carries its sync stamp; the queued
        // copy below must not, or the logbook would show PENDING SYNC.
        final data = await _client
            .from('dive_logs')
            .insert({
              ...payload,
              'synced_at': DateTime.now().toIso8601String(),
            })
            .select()
            .single();
        return DiveLog.fromJson(data);
      } on PostgrestException catch (error) {
        // A refused row (RLS, constraint) must surface, not retry forever;
        // a transient host failure still falls through to the queue.
        if (!isTransientPostgrestFailure(error)) rethrow;
      } catch (_) {
        // Connection dropped mid-submit: fall through to the queue so the
        // dive is not lost. The client-generated id makes the retry safe.
      }
    }

    await _syncManager.enqueue(
      SyncEntityType.diveLog,
      payload,
      tableName: 'dive_logs',
      operation: SyncOperationType.insert,
    );

    return DiveLog.fromJson({
      ...payload,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> update({
    required String userId,
    required String id,
    required DiveLogCreateInput input,
    required bool isOnline,
  }) async {
    _validate(input);
    final payload = input.toPayload(userId, id);

    if (isOnline) {
      try {
        await _client.from('dive_logs').update(payload).eq('id', id);
        return;
      } on PostgrestException catch (error) {
        if (!isTransientPostgrestFailure(error)) rethrow;
      } catch (_) {
        // Offline mid-save: queue the update instead of losing the edit.
      }
    }

    await _syncManager.enqueue(
      SyncEntityType.diveLog,
      input.toPayload(userId, id, synced: false),
      tableName: 'dive_logs',
      operation: SyncOperationType.update,
    );
  }

  Future<void> delete({
    required String id,
    required bool isOnline,
  }) async {
    if (isOnline) {
      try {
        await _client.from('dive_logs').delete().eq('id', id);
        return;
      } on PostgrestException catch (error) {
        if (!isTransientPostgrestFailure(error)) rethrow;
      } catch (_) {
        // Offline: queue the delete.
      }
    }

    await _syncManager.enqueue(
      SyncEntityType.diveLog,
      {'id': id},
      tableName: 'dive_logs',
      operation: SyncOperationType.delete,
    );
  }

  void _validate(DiveLogCreateInput input) {
    final validation = validateDiveLogInput(
      diveDate: input.diveDate,
      maxDepthM: input.maxDepthM,
      durationMin: input.durationMin,
      avgDepthM: input.avgDepthM,
      rating: input.rating,
      tankStartBar: input.tankStartBar,
      tankEndBar: input.tankEndBar,
    );
    if (!validation.isValid) {
      throw ArgumentError(validation.errors.values.join(', '));
    }
  }
}

final diveLogsRepositoryProvider = Provider<DiveLogsRepository>((ref) {
  return DiveLogsRepository(
    ref.watch(supabaseClientProvider),
    ref.watch(syncManagerProvider),
  );
});

final diveLogsProvider = FutureProvider<List<DiveLog>>((ref) async {
  // Refetch once the offline queue drains, so PENDING SYNC clears by itself.
  ref.watch(syncEpochProvider);
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];
  return ref.watch(diveLogsRepositoryProvider).fetchForUser(user.id);
});

final diveLogProvider = FutureProvider.family<DiveLog?, String>((ref, id) {
  // A shared link carries only the id. RLS decides what this viewer may
  // read: their own dive, or any dive whose diver keeps a public logbook.
  return ref
      .watch(diveLogsRepositoryProvider)
      .fetchById(id, ref.watch(currentUserProvider)?.id);
});
