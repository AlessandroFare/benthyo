import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/models/dive_log.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/utils/geo_utils.dart';

/// Trips are read and written straight from Supabase. RLS already scopes
/// `trips` / `trip_members` / `trip_sites` to the leader and members, so the
/// list needs no filter and the screens work with the API undeployed.

class TripSummary {
  const TripSummary({
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
    this.region,
  });

  final String id;
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final String? region;

  factory TripSummary.fromJson(Map<String, dynamic> json) => TripSummary(
        id: json['id'] as String,
        name: json['name'] as String,
        startDate: DateTime.parse(json['start_date'] as String),
        endDate: DateTime.parse(json['end_date'] as String),
        region: json['region'] as String?,
      );
}

class TripSite {
  const TripSite({
    required this.siteId,
    required this.name,
    required this.sortOrder,
    this.region,
    this.countryCode,
    this.latitude,
    this.longitude,
    this.heroImage,
    this.plannedDate,
  });

  final String siteId;
  final String name;
  final int sortOrder;
  final String? region;
  final String? countryCode;
  final double? latitude;
  final double? longitude;
  final String? heroImage;
  final DateTime? plannedDate;
}

class TripMember {
  const TripMember({
    required this.userId,
    required this.role,
    required this.waiverSigned,
    required this.medicalComplete,
    this.name,
    this.username,
    this.avatarUrl,
  });

  final String userId;
  final String role;
  final bool waiverSigned;
  final bool medicalComplete;
  final String? name;
  final String? username;
  final String? avatarUrl;
}

class TripDetail {
  const TripDetail({
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
    required this.isLeader,
    required this.sites,
    required this.members,
    this.region,
    this.notes,
  });

  final String id;
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final bool isLeader;
  final List<TripSite> sites;
  final List<TripMember> members;
  final String? region;
  final String? notes;
}

final tripsProvider = FutureProvider<List<TripSummary>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  if (ref.watch(currentUserProvider) == null) return const [];
  final data = await client
      .from('trips')
      .select('id, name, start_date, end_date, region')
      .order('start_date', ascending: false);
  return (data as List)
      .map((e) => TripSummary.fromJson(e as Map<String, dynamic>))
      .toList();
});

final tripDetailProvider =
    FutureProvider.family<TripDetail?, String>((ref, tripId) async {
  final client = ref.watch(supabaseClientProvider);
  final me = ref.watch(currentUserProvider);
  if (me == null) return null;

  final row = await client
      .from('trips')
      .select('*')
      .eq('id', tripId)
      .maybeSingle();
  if (row == null) return null;

  final siteRows = await client
      .from('trip_sites')
      .select(
        'sort_order, planned_date, '
        'site:dive_sites(id, name, region, country_code, location, metadata)',
      )
      .eq('trip_id', tripId)
      .order('sort_order');
  final memberRows = await client
      .from('trip_members')
      .select(
        'user_id, role, waiver_signed, medical_complete, '
        'user:users(full_name, username, avatar_url)',
      )
      .eq('trip_id', tripId)
      .order('joined_at');

  final sites = <TripSite>[];
  for (final entry in (siteRows as List).cast<Map<String, dynamic>>()) {
    final site = entry['site'] as Map<String, dynamic>?;
    if (site == null) continue;
    final point = parseGeography(site['location']);
    sites.add(
      TripSite(
        siteId: site['id'] as String,
        name: site['name'] as String? ?? 'Site',
        sortOrder: (entry['sort_order'] as num?)?.toInt() ?? 0,
        region: site['region'] as String?,
        countryCode: site['country_code'] as String?,
        latitude: point?.latitude,
        longitude: point?.longitude,
        heroImage:
            (site['metadata'] as Map<String, dynamic>?)?['hero_image'] as String?,
        plannedDate: entry['planned_date'] != null
            ? DateTime.tryParse(entry['planned_date'] as String)
            : null,
      ),
    );
  }

  final members = <TripMember>[];
  for (final entry in (memberRows as List).cast<Map<String, dynamic>>()) {
    final user = entry['user'] as Map<String, dynamic>? ?? const {};
    members.add(
      TripMember(
        userId: entry['user_id'] as String,
        role: entry['role'] as String? ?? 'member',
        waiverSigned: entry['waiver_signed'] == true,
        medicalComplete: entry['medical_complete'] == true,
        name: user['full_name'] as String?,
        username: user['username'] as String?,
        avatarUrl: user['avatar_url'] as String?,
      ),
    );
  }

  return TripDetail(
    id: row['id'] as String,
    name: row['name'] as String,
    startDate: DateTime.parse(row['start_date'] as String),
    endDate: DateTime.parse(row['end_date'] as String),
    isLeader: row['leader_id'] == me.id,
    sites: sites,
    members: members,
    region: row['region'] as String?,
    notes: row['notes'] as String?,
  );
});

/// Dives the signed-in diver logged inside the trip window. This is the trip
/// "Timeline": what actually happened, next to the plan.
final tripDivesProvider =
    FutureProvider.family<List<DiveLog>, String>((ref, tripId) async {
  final trip = await ref.watch(tripDetailProvider(tripId).future);
  final me = ref.watch(currentUserProvider);
  if (trip == null || me == null) return const [];
  final client = ref.watch(supabaseClientProvider);

  final end = trip.endDate.add(const Duration(days: 1));
  final data = await client
      .from('dive_logs')
      .select()
      .eq('user_id', me.id)
      .gte('dive_date', _date(trip.startDate))
      .lt('dive_date', _date(end))
      .order('dive_date');
  return (data as List)
      .map((e) => DiveLog.fromJson(e as Map<String, dynamic>))
      .toList();
});

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Distinct species spotted across the trip's dives, for the recap card.
final tripSpeciesProvider =
    FutureProvider.family<List<String>, String>((ref, tripId) async {
  final dives = await ref.watch(tripDivesProvider(tripId).future);
  if (dives.isEmpty) return const [];
  final client = ref.watch(supabaseClientProvider);
  final ids = dives.map((d) => d.id).toList();
  final rows = await client
      .from('sightings')
      .select('species_id')
      .inFilter('dive_log_id', ids);
  return (rows as List)
      .cast<Map<String, dynamic>>()
      .map((r) => r['species_id'] as String)
      .toSet()
      .toList();
});

final tripRepositoryProvider = Provider<TripRepository>(
  (ref) => TripRepository(ref),
);

class TripRepository {
  TripRepository(this._ref);

  final Ref _ref;

  SupabaseClient get _client => _ref.read(supabaseClientProvider);

  Future<String?> create({
    required String name,
    required DateTime start,
    required DateTime end,
    String? region,
  }) async {
    final me = _ref.read(currentUserProvider);
    if (me == null) return null;
    final row = await _client
        .from('trips')
        .insert({
          'leader_id': me.id,
          'name': name,
          'start_date': _date(start),
          'end_date': _date(end),
          'region': region,
        })
        .select('id')
        .single();
    _ref.invalidate(tripsProvider);
    return row['id'] as String?;
  }

  Future<void> addSite({
    required String tripId,
    required String siteId,
    DateTime? plannedDate,
  }) async {
    final existing = await _client
        .from('trip_sites')
        .select('sort_order')
        .eq('trip_id', tripId)
        .order('sort_order', ascending: false)
        .limit(1);
    final next = existing.isNotEmpty
        ? ((existing.first['sort_order'] as num?)?.toInt() ?? 0) + 1
        : 0;
    await _client.from('trip_sites').insert({
      'trip_id': tripId,
      'dive_site_id': siteId,
      'sort_order': next,
      'planned_date': plannedDate == null ? null : _date(plannedDate),
    });
    _ref.invalidate(tripDetailProvider(tripId));
  }

  Future<void> removeSite(String tripId, String siteId) async {
    await _client
        .from('trip_sites')
        .delete()
        .eq('trip_id', tripId)
        .eq('dive_site_id', siteId);
    _ref.invalidate(tripDetailProvider(tripId));
  }

  /// Adds a diver by username; throws when the username is unknown.
  Future<void> invite(String tripId, String username) async {
    final row = await _client
        .from('users')
        .select('id')
        .eq('username', username.replaceFirst('@', '').trim())
        .maybeSingle();
    if (row == null) throw Exception('No diver called @$username');
    await _client.from('trip_members').upsert(
      {
        'trip_id': tripId,
        'user_id': row['id'],
        'role': 'member',
      },
      // Re-inviting is a no-op: DO UPDATE would need an UPDATE policy the
      // table deliberately does not have, and the unique key is not the id.
      onConflict: 'trip_id,user_id',
      ignoreDuplicates: true,
    );
    _ref.invalidate(tripDetailProvider(tripId));
  }

}
