import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/models/operator.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/utils/geo_utils.dart';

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

  Future<Operator?> fetchById(String id) async {
    final data =
        await _client.from('operators').select().eq('id', id).maybeSingle();
    if (data == null) return null;
    return Operator.fromJson(data);
  }

  /// Every listed centre that has coordinates, paged past the 1000-row REST
  /// cap. Unclaimed imports are included: the Explore chart is how a diver
  /// discovers a centre, and hiding them would leave five pins on a world map.
  Future<List<OperatorMapPoint>> fetchMapPoints() async {
    const page = 1000;
    final points = <OperatorMapPoint>[];
    for (var from = 0;; from += page) {
      final data = await _client
          .from('operators')
          .select('id,name,location')
          .isFilter('deleted_at', null)
          .order('id')
          .range(from, from + page - 1);
      final rows = (data as List).cast<Map<String, dynamic>>();
      for (final row in rows) {
        final location = parseGeography(row['location']);
        if (location == null) continue;
        points.add(OperatorMapPoint(
          id: row['id'] as String,
          name: row['name'] as String,
          location: location,
        ));
      }
      if (rows.length < page) break;
    }
    return points;
  }
}

final operatorsRepositoryProvider = Provider<OperatorsRepository>((ref) {
  return OperatorsRepository(ref.watch(supabaseClientProvider));
});

final operatorsProvider = FutureProvider<List<Operator>>((ref) {
  return ref.watch(operatorsRepositoryProvider).fetchAll();
});

final operatorProvider = FutureProvider.family<Operator?, String>((ref, id) {
  return ref.watch(operatorsRepositoryProvider).fetchById(id);
});

/// All centre pins for the Explore chart.
final operatorMapPointsProvider =
    FutureProvider<List<OperatorMapPoint>>((ref) {
  return ref.watch(operatorsRepositoryProvider).fetchMapPoints();
});
