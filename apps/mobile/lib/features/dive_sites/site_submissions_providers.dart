import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/models/enums.dart';
import '../../core/models/site_submission.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/utils/geo_utils.dart';

/// Diver-proposed dive sites. Written and read straight from Supabase: RLS
/// (migration 076) lets a diver file only their own open submission and see
/// only their own rows, and nothing is public until a moderator approves it —
/// so an insert needs no API round-trip and cannot reach the catalogue.
class SiteSubmissionsRepository {
  SiteSubmissionsRepository(this._client);

  final SupabaseClient _client;

  Future<void> submit({
    required String name,
    required String countryCode,
    String? region,
    String? description,
    required LatLng location,
    required double depthMin,
    required double depthMax,
    required SiteDifficulty difficulty,
    required SiteType siteType,
    required AccessType accessType,
    String? notes,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Sign in to suggest a dive site');
    }
    await _client.from('site_submissions').insert({
      'submitter_id': userId,
      'name': name,
      'country_code': countryCode,
      'region': region,
      'description': description,
      'location': geographyToWkt(location),
      'depth_min': depthMin,
      'depth_max': depthMax,
      'difficulty': difficulty.dbValue,
      'site_type': siteType.dbValue,
      'access_type': accessType.dbValue,
      'notes': notes,
    });
  }

  /// Take back a suggestion that has not been reviewed yet. RLS (migration
  /// 083) allows only the submitter's own open rows, so a resolved one is a
  /// no-op.
  Future<void> withdraw(String id) async {
    await _client.from('site_submissions').delete().eq('id', id);
  }

  Future<List<SiteSubmission>> fetchMine() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return const [];
    final data = await _client
        .from('site_submissions')
        .select()
        .eq('submitter_id', userId)
        .order('created_at', ascending: false)
        .limit(50);
    final rows = (data as List).cast<Map<String, dynamic>>();
    return rows.map(SiteSubmission.fromJson).toList();
  }
}

final siteSubmissionsRepositoryProvider = Provider<SiteSubmissionsRepository>(
  (ref) => SiteSubmissionsRepository(ref.watch(supabaseClientProvider)),
);

/// The diver's own suggestions and where each one stands.
final mySiteSubmissionsProvider = FutureProvider<List<SiteSubmission>>(
  (ref) => ref.watch(siteSubmissionsRepositoryProvider).fetchMine(),
);
