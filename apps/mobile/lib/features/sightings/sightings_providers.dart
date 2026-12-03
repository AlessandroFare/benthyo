import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/citizen_science_impact.dart';
import '../../core/models/enums.dart';
import '../../core/models/sighting.dart';
import '../../core/models/sighting_photo.dart';
import '../../core/offline/postgrest_failure.dart';
import '../../core/offline/sync_manager.dart';
import '../../core/supabase/supabase_client.dart';

/// Newest first, one row per id, at most [limit]. A species search and a
/// dive-site search can return the same sighting; the first copy wins.
List<SightingWithDetails> mergeSightings(
  Iterable<SightingWithDetails> sightings, {
  required int limit,
}) {
  final seen = <String>{};
  final items = <SightingWithDetails>[];
  for (final sighting in sightings) {
    if (seen.add(sighting.id)) items.add(sighting);
  }
  items.sort((a, b) => b.observedAt.compareTo(a.observedAt));
  return items.length > limit ? items.sublist(0, limit) : items;
}

class SightingsRepository {
  SightingsRepository(this._client, this._syncManager);

  final SupabaseClient _client;
  final SyncManager _syncManager;
  final _uuid = const Uuid();

  Future<List<SightingWithDetails>> fetchFeed({int limit = 50}) async {
    // `nullsFirst: true` is not cosmetic: the client otherwise asks for
    // `observed_at DESC NULLS LAST`, which no index on the 180k-row table
    // satisfies, so Postgres sorted every row and the statement hit the
    // 8 s timeout ("canceling statement due to statement timeout").
    final data = await _client
        .from('sightings')
        .select(
          '*, dive_sites(name), species(scientific_name, common_name, image_url)',
        )
        .order('observed_at', ascending: false, nullsFirst: true)
        .limit(limit);
    final rows = (data as List).cast<Map<String, dynamic>>();
    // The feed is a public table with imported rows; the same id can occur
    // twice in one page (duplicate imports), which reads as a repeated card.
    // Keep the first and drop the rest.
    final seen = <String>{};
    final items = <SightingWithDetails>[];
    for (final row in rows) {
      final sighting = SightingWithDetails.fromJson(row);
      if (seen.add(sighting.id)) items.add(sighting);
    }
    return items;
  }

  /// Total rows in `sightings`, for the feed header. `estimated` reads the
  /// planner's statistics (~200 ms); `exact` runs COUNT(*) over 180k rows and
  /// took ~2 s, sometimes timing out, so the figure can trail the newest row.
  Future<int?> fetchTotalCount() async {
    try {
      final response = await _client
          .from('sightings')
          .select('id')
          .limit(1)
          .count(CountOption.estimated);
      return response.count;
    } catch (_) {
      return null;
    }
  }

  /// Sightings whose species or dive site matches [query], newest first.
  ///
  /// Names are resolved to ids first: filtering `sightings` through the
  /// embedded name made Postgres sort/scan and hit the 8 s statement timeout,
  /// while `species_id in (...)` uses `idx_sightings_species`. PostgREST
  /// cannot OR across two embedded tables, so the two id lists are queried
  /// separately and merged here. Measured ~0.5 s each, ~0.9 s for the pair.
  Future<List<SightingWithDetails>> searchFeed(
    String query, {
    int limit = 50,
  }) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    // A comma or paren would break the filter value.
    final safe = q.replaceAll(RegExp(r'[,()]'), ' ');

    final speciesRows = await _client
        .from('species')
        .select('id')
        .or('common_name.ilike.%$safe%,scientific_name.ilike.%$safe%')
        .limit(30);
    final siteRows = await _client
        .from('dive_sites')
        .select('id')
        .or('name.ilike.%$safe%,region.ilike.%$safe%')
        .limit(30);

    final speciesIds = [
      for (final row in (speciesRows as List).cast<Map<String, dynamic>>())
        row['id'] as String,
    ];
    final siteIds = [
      for (final row in (siteRows as List).cast<Map<String, dynamic>>())
        row['id'] as String,
    ];
    if (speciesIds.isEmpty && siteIds.isEmpty) return const [];

    const select =
        '*, dive_sites(name), species(common_name, scientific_name, image_url)';
    Future<List<Map<String, dynamic>>> page(
      String column,
      List<String> ids,
    ) async {
      final data = await _client
          .from('sightings')
          .select(select)
          .inFilter(column, ids)
          .order('observed_at', ascending: false, nullsFirst: true)
          .limit(limit);
      return (data as List).cast<Map<String, dynamic>>();
    }

    final rows = [
      if (speciesIds.isNotEmpty) ...await page('species_id', speciesIds),
      if (siteIds.isNotEmpty) ...await page('dive_site_id', siteIds),
    ];

    return mergeSightings(rows.map(SightingWithDetails.fromJson), limit: limit);
  }

  /// Calls the `citizen_science_impact` RPC and returns the parsed result.
  /// Returns a zeroed-out model if the user has no sightings or is offline.
  Future<CitizenScienceImpact> fetchImpact(String userId) async {
    try {
      final data = await _client.rpc<Map<String, dynamic>>(
        'citizen_science_impact',
        params: {'p_user_id': userId},
      );
      return CitizenScienceImpact.fromJson(
          Map<String, dynamic>.from(data as Map),);
    } catch (_) {
      return const CitizenScienceImpact(
        totalSightings: 0,
        inatContributed: 0,
        gbifContributed: 0,
        databasesCount: 0,
      );
    }
  }

  // ─── Photo gallery methods ─────────────────────────────────────────────────

  /// Fetches all photos for [sightingId] ordered by [sort_order].
  Future<List<SightingPhoto>> fetchPhotosForSighting(String sightingId) async {
    final data = await _client
        .from('sighting_photos')
        .select()
        .eq('sighting_id', sightingId)
        .order('sort_order')
        .order('created_at');
    final rows = (data as List).cast<Map<String, dynamic>>();
    return rows.map(SightingPhoto.fromJson).toList();
  }

  /// Inserts a photo row for [sightingId].
  ///
  /// [storagePathOrUrl] is the Supabase Storage path; [publicUrl] is the
  /// resolved CDN URL. If the caller only has a URL (legacy path), pass the
  /// same value for both parameters.
  Future<SightingPhoto> addPhoto({
    required String sightingId,
    required String userId,
    required String storagePath,
    required String publicUrl,
    String? caption,
    int sortOrder = 0,
  }) async {
    final data = await _client
        .from('sighting_photos')
        .insert({
          'sighting_id': sightingId,
          'user_id': userId,
          'storage_path': storagePath,
          'public_url': publicUrl,
          'caption': caption,
          'sort_order': sortOrder,
        })
        .select()
        .single();
    return SightingPhoto.fromJson(data);
  }

  /// Deletes [photoId] (caller must own the row — enforced by RLS).
  Future<void> deletePhoto(String photoId) async {
    await _client.from('sighting_photos').delete().eq('id', photoId);
  }

  // ─── Sighting fetch methods ────────────────────────────────────────────────

  Future<List<SightingWithDetails>> fetchForUser(String userId) async {
    final data = await _client
        .from('sightings')
        .select(
          '*, dive_sites(name), species(scientific_name, common_name, image_url)',
        )
        .eq('user_id', userId)
        .order('observed_at', ascending: false);
    final rows = (data as List).cast<Map<String, dynamic>>();
    return rows.map(SightingWithDetails.fromJson).toList();
  }

  /// Marine life attached to one dive log.
  Future<List<SightingWithDetails>> fetchForDive(String diveLogId) async {
    final data = await _client
        .from('sightings')
        .select(
          '*, dive_sites(name), species(scientific_name, common_name, image_url)',
        )
        .eq('dive_log_id', diveLogId)
        .order('created_at');
    final rows = (data as List).cast<Map<String, dynamic>>();
    return rows.map(SightingWithDetails.fromJson).toList();
  }

  Future<Sighting> create({
    required String userId,
    required String diveSiteId,
    required String speciesId,
    required DateTime observedAt,
    required ConfidenceLevel confidence,
    int count = 1,
    double? depthM,
    String? notes,
    String? diveLogId,
    List<String> photoUrls = const [],
    required bool isOnline,
  }) async {
    final id = _uuid.v4();
    final payload = {
      'id': id,
      'user_id': userId,
      'dive_site_id': diveSiteId,
      'species_id': speciesId,
      'dive_log_id': diveLogId,
      'observed_at': observedAt.toIso8601String(),
      'depth_m': depthM,
      'count': count,
      'confidence_level': confidence.dbValue,
      'notes': notes,
      'behavior_tags': <String>[],
      'photo_urls': photoUrls,
      'source': SightingSource.user.dbValue,
    };

    if (isOnline) {
      try {
        final data =
            await _client.from('sightings').insert(payload).select().single();
        return Sighting.fromJson(data);
      } on PostgrestException catch (error) {
        // A refused row must surface, not retry forever; a transient host
        // failure still falls through to the queue.
        if (!isTransientPostgrestFailure(error)) rethrow;
      } catch (_) {
        // Connection dropped mid-submit: fall through to the queue so the
        // sighting is not lost. The client-generated id makes the retry safe.
      }
    }

    await _syncManager.enqueue(
      SyncEntityType.sighting,
      payload,
      tableName: 'sightings',
      operation: SyncOperationType.insert,
    );

    return Sighting.fromJson({
      ...payload,
      'water_temp_c': null,
      'visibility_m': null,
      'verified_by': null,
      'verified_at': null,
      'location': null,
      'external_id': null,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }
}

final sightingsRepositoryProvider = Provider<SightingsRepository>((ref) {
  return SightingsRepository(
    ref.watch(supabaseClientProvider),
    ref.watch(syncManagerProvider),
  );
});

/// How many 50-row pages the feed has loaded. Bumped as the diver scrolls;
/// the header count and the list both grow from the same value.
final sightingsFeedPagesProvider = StateProvider<int>((ref) => 1);

const sightingsPageSize = 50;

final sightingsFeedProvider = FutureProvider<List<SightingWithDetails>>((ref) {
  final pages = ref.watch(sightingsFeedPagesProvider);
  return ref
      .watch(sightingsRepositoryProvider)
      .fetchFeed(limit: pages * sightingsPageSize);
});

/// The header count is the whole table, so it does not grow page by page.
final sightingsTotalProvider = FutureProvider<int?>((ref) {
  return ref.watch(sightingsRepositoryProvider).fetchTotalCount();
});

/// Sightings matching a species or dive-site name. Backs the feed's search
/// field; the feed itself is paged, so a search is its own query.
final sightingsSearchProvider =
    FutureProvider.family<List<SightingWithDetails>, String>((ref, query) {
  return ref.watch(sightingsRepositoryProvider).searchFeed(query);
});

final userSightingsProvider =
    FutureProvider<List<SightingWithDetails>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];
  return ref.watch(sightingsRepositoryProvider).fetchForUser(user.id);
});

/// Marine life recorded on one dive log, shown in the dive detail.
final sightingsForDiveProvider =
    FutureProvider.family<List<SightingWithDetails>, String>((ref, diveLogId) {
  return ref.watch(sightingsRepositoryProvider).fetchForDive(diveLogId);
});

/// Fetches all [SightingPhoto] rows for a given sighting ID.
/// Automatically refreshed when [sightingsRepositoryProvider] is invalidated.
final sightingPhotosProvider =
    FutureProvider.family<List<SightingPhoto>, String>((ref, sightingId) {
  return ref.watch(sightingsRepositoryProvider).fetchPhotosForSighting(
        sightingId,
      );
});

/// Fetches the citizen-science contribution counts for the current user
/// by calling the `citizen_science_impact` Postgres RPC.
final citizenScienceImpactProvider =
    FutureProvider<CitizenScienceImpact?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  return ref.watch(sightingsRepositoryProvider).fetchImpact(user.id);
});
