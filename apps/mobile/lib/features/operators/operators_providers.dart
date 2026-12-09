import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/models/operator.dart';
import '../../core/supabase/supabase_client.dart';

/// The Explore map needs only a pin's coordinates and a name. Loading the
/// whole `Operator` (description, billing fields) for eight thousand rows would
/// be wasteful on a boat connection.
class OperatorMapPoint {
  const OperatorMapPoint({
    required this.id,
    required this.name,
    required this.location,
  });

  final String id;
  final String name;
  final LatLng location;
}

class OperatorsRepository {
  OperatorsRepository(this._client);

  final SupabaseClient _client;

  Future<List<Operator>> fetchAll({int limit = 100}) async {
    // Imported Google Maps dive centres are staged unclaimed; they stay out of
    // the public list until an owner claims the listing.
    final data = await _client
        .from('operators')
        .select()
        .isFilter('metadata->>unclaimed', null)
        .order('name')
        .limit(limit);
    final rows = (data as List).cast<Map<String, dynamic>>();
    return rows.map(Operator.fromJson).toList();
  }

  /// Full rows for a name search over the whole directory, claimed or not.
  /// Backs the Operators screen's search, and — mapped to points — the
  /// dive-log "Dive center" field and the entry/exit GPS pickers.
  Future<List<Operator>> searchDirectory(String query) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    // A comma or paren would break the filter value; strip them like the
    // dive-site search does.
    final safe = q.replaceAll(RegExp(r'[,()]'), ' ');
    final data = await _client
        .from('operators')
        .select()
        .isFilter('deleted_at', null)
        .ilike('name', '%$safe%')
        .order('name', ascending: true)
        .limit(50);
    final rows = (data as List).cast<Map<String, dynamic>>();
    return rows.map(Operator.fromJson).toList();
  }

  /// Name search over every centre that has coordinates.
  Future<List<OperatorMapPoint>> searchCentres(String query) async {
    final centres = await searchDirectory(query);
    return [
      for (final centre in centres)
        if (centre.location != null)
          OperatorMapPoint(
            id: centre.id,
            name: centre.name,
            location: centre.location!,
          ),
    ];
  }

  /// The centres this diver follows, for the Operators screen. `operator_follows`
  /// is readable only for your own rows, so this is always "mine".
  Future<List<Operator>> fetchFollowed() async {
    final me = _client.auth.currentUser;
    if (me == null) return const [];
    final data = await _client
        .from('operator_follows')
        .select('operators!inner(*)')
        .eq('user_id', me.id)
        .isFilter('operators.deleted_at', null);
    final rows = (data as List).cast<Map<String, dynamic>>();
    final operators = [
      for (final row in rows)
        if (row['operators'] is Map)
          Operator.fromJson(Map<String, dynamic>.from(row['operators'] as Map)),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return operators;
  }

  /// Full rows for a set of ids, claimed or not: the Explore directory lists
  /// the same centres as the chart pins.
  Future<List<Operator>> fetchByIds(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final data = await _client
        .from('operators')
        .select()
        .inFilter('id', ids)
        .isFilter('deleted_at', null);
    final rows = (data as List).cast<Map<String, dynamic>>();
    return rows.map(Operator.fromJson).toList();
  }

  /// Every listed centre, a page at a time, for the "show all" list: the
  /// directory holds thousands of rows, so they cannot all load at once.
  Future<List<Operator>> fetchPage({
    required int offset,
    int limit = operatorPageSize,
  }) async {
    final data = await _client
        .from('operators')
        .select()
        .isFilter('deleted_at', null)
        .order('name')
        .range(offset, offset + limit - 1);
    final rows = (data as List).cast<Map<String, dynamic>>();
    return rows.map(Operator.fromJson).toList();
  }

  /// Total listed centres, for the "Show all N" label.
  Future<int> countListed() async {
    final count =
        await _client.from('operators').count().isFilter('deleted_at', null);
    return count;
  }

  Future<Operator?> fetchById(String id) async {
    final data =
        await _client.from('operators').select().eq('id', id).maybeSingle();
    if (data == null) return null;
    return Operator.fromJson(data);
  }

  /// Every listed centre that has coordinates, in one answer. Unclaimed imports
  /// are included: the Explore chart is how a diver discovers a centre, and
  /// hiding them would leave five pins on a world map. `operator_map_points`
  /// (migration 145) returns [lat, lng, id, name].
  Future<List<OperatorMapPoint>> fetchMapPoints() async {
    final data = await _client.rpc<Map<String, dynamic>>('operator_map_points');
    final rows = (data['points'] as List? ?? const []).cast<List<dynamic>>();
    return [
      for (final row in rows)
        OperatorMapPoint(
          id: row[2] as String,
          name: row[3] as String,
          location: LatLng(
            (row[0] as num).toDouble(),
            (row[1] as num).toDouble(),
          ),
        ),
    ];
  }
}

final operatorsRepositoryProvider = Provider<OperatorsRepository>((ref) {
  return OperatorsRepository(ref.watch(supabaseClientProvider));
});

final operatorsProvider = FutureProvider<List<Operator>>((ref) {
  return ref.watch(operatorsRepositoryProvider).fetchAll();
});

/// How many rows one "show all" page holds.
const operatorPageSize = 100;

/// Full rows by id, for the centres the chart shows.
final operatorsByIdsProvider =
    FutureProvider.family<List<Operator>, String>((ref, ids) {
  if (ids.isEmpty) return const <Operator>[];
  return ref.watch(operatorsRepositoryProvider).fetchByIds(ids.split(','));
});

/// The size of the whole centre directory.
final operatorCountProvider = FutureProvider<int>((ref) {
  return ref.watch(operatorsRepositoryProvider).countListed();
});

/// One page of the whole centre directory.
final operatorPageProvider = FutureProvider.family<List<Operator>, int>(
  (ref, page) => ref.watch(operatorsRepositoryProvider).fetchPage(
        offset: page * operatorPageSize,
      ),
);

final operatorProvider = FutureProvider.family<Operator?, String>((ref, id) {
  return ref.watch(operatorsRepositoryProvider).fetchById(id);
});

/// All centre pins for the Explore chart.
final operatorMapPointsProvider = FutureProvider<List<OperatorMapPoint>>((ref) {
  return ref.watch(operatorsRepositoryProvider).fetchMapPoints();
});

/// Centre name search for the dive-log pickers.
final operatorSearchProvider =
    FutureProvider.family<List<OperatorMapPoint>, String>((ref, query) {
  return ref.watch(operatorsRepositoryProvider).searchCentres(query);
});

/// Full-row name search over the whole directory, for the Operators screen.
final operatorDirectorySearchProvider =
    FutureProvider.family<List<Operator>, String>((ref, query) {
  return ref.watch(operatorsRepositoryProvider).searchDirectory(query);
});

/// The centres the signed-in diver follows.
final followedOperatorsProvider = FutureProvider<List<Operator>>((ref) {
  return ref.watch(operatorsRepositoryProvider).fetchFollowed();
});
