import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/utils/geo_utils.dart';
import '../dive_sites/services/marine_currents_service.dart';

/// Departures and bookings are read straight from Supabase (RLS scopes both
/// tables): the read used to go through the API, whose free host sleeps after
/// ~15 minutes, so the "Upcoming trips" row spun for a minute before showing
/// "no trips". Writes still go through the API, which owns `book_slot` and the
/// payment path.

/// Departures a diver can join. `operatorId` narrows to one centre's trips;
/// null is the whole catalogue. A slot travels as the JSON row, so the screens
/// and the server keep one shape.
final availableSlotsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String?>(
        (ref, operatorId) async {
  final client = ref.watch(supabaseClientProvider);
  final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

  var query = client
      .from('booking_slots')
      .select(
        '*, operator:operators(id, slug, name), '
        'dive_site:dive_sites(id, name, slug, location, metadata)',
      )
      .eq('is_active', true)
      .gte('trip_date', today);
  if (operatorId != null) query = query.eq('operator_id', operatorId);

  final data = await query
      .order('trip_date', ascending: true)
      .order('depart_at', ascending: true);
  return (data as List).cast<Map<String, dynamic>>();
});

final myBookingsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final me = client.auth.currentUser?.id;
  if (me == null) return const [];

  final data = await client
      .from('bookings')
      .select(
        '*, slot:booking_slots(*, dive_site:dive_sites(id, name, slug, location, metadata)), '
        'operator:operators(id, slug, name, phone, metadata)',
      )
      .eq('user_id', me)
      .order('created_at', ascending: false);
  return (data as List).cast<Map<String, dynamic>>();
});

/// The departures a diver is already on (confirmed or seat held). The
/// departures lists read this so a slot they hold shows "Booked" instead of
/// offering a second seat: the RPC refuses a duplicate anyway, this keeps the
/// button honest.
Set<String> activeBookedSlotIds(List<Map<String, dynamic>> bookings) => {
      for (final b in bookings)
        if (b['status'] != 'cancelled' && b['slot_id'] != null)
          b['slot_id'] as String,
    };

/// Departures this diver is waiting on. Read straight from Supabase, like the
/// bookings list, so the row can say "On waitlist" without the API waking up.
final myWaitlistProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final me = client.auth.currentUser?.id;
  if (me == null) return const [];

  final data = await client
      .from('booking_waitlist')
      .select('id, slot_id, created_at')
      .eq('user_id', me);
  return (data as List).cast<Map<String, dynamic>>();
});

Set<String> waitlistedSlotIds(List<Map<String, dynamic>> rows) => {
      for (final row in rows)
        if (row['slot_id'] != null) row['slot_id'] as String,
    };

/// The waitlist is a plain row with a unique (slot, user): the RPC is still
/// the guard, because a full list has to be re-checked server-side.
Future<void> joinWaitlist(String slotId) async {
  final client = supabase;
  final me = client.auth.currentUser?.id;
  if (me == null) throw StateError('Sign in to join a waitlist');
  await client.rpc<dynamic>(
    'join_waitlist',
    params: {
      'p_slot_id': slotId,
      'p_user_id': me,
    },
  );
}

Future<void> leaveWaitlist(String slotId) async {
  final client = supabase;
  final me = client.auth.currentUser?.id;
  if (me == null) throw StateError('Sign in to leave a waitlist');
  await client.rpc<dynamic>(
    'leave_waitlist',
    params: {
      'p_slot_id': slotId,
      'p_user_id': me,
    },
  );
}

/// The diver's own documents (nitrox/insurance/medical) that this departure
/// would flag. Read before confirming, so the warning is not a surprise after
/// the seat is held.
final slotWarningsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>(
        (ref, slotId) async {
  final client = ref.watch(supabaseClientProvider);
  if (client.auth.currentUser == null) return const [];
  final data = await client
      .rpc<dynamic>('my_slot_warnings', params: {'p_slot_id': slotId});
  return (data as List? ?? const [])
      .map((e) => (e as Map).cast<String, dynamic>())
      .toList();
});

/// The sea on a departure's date at its site. Open-Meteo, free and keyless;
/// only read when the slot has a pinned site inside the week ahead.
class DepartureSeaRequest {
  const DepartureSeaRequest(this.lat, this.lng, this.date);

  final double lat;
  final double lng;
  final DateTime date;

  @override
  bool operator ==(Object other) =>
      other is DepartureSeaRequest &&
      other.lat == lat &&
      other.lng == lng &&
      other.date == date;

  @override
  int get hashCode => Object.hash(lat, lng, date);
}

final departureSeaProvider =
    FutureProvider.family<DepartureSea?, DepartureSeaRequest>((ref, req) async {
  return MarineCurrentsService()
      .fetchDepartureSea(LatLng(req.lat, req.lng), req.date);
});

/// Departures within [km] of where the diver is standing, nearest first.
/// Empty when location is denied or no site has coordinates — the browser
/// still shows the full catalogue below.
final nearbySlotsProvider = FutureProvider.family<
    List<({Map<String, dynamic> slot, double km})>, double>((ref, km) async {
  final slots = await ref.watch(availableSlotsProvider(null).future);

  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    return const [];
  }
  final position = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.low,
      timeLimit: Duration(seconds: 10),
    ),
  );

  const distance = Distance();
  final near = <({Map<String, dynamic> slot, double km})>[];
  for (final slot in slots) {
    final site = slot['dive_site'] as Map<String, dynamic>?;
    final point = parseGeography(site?['location']);
    final lat = point?.latitude;
    final lng = point?.longitude;
    if (lat == null || lng == null) continue;
    final meters = distance.as(
      LengthUnit.Meter,
      LatLng(position.latitude, position.longitude),
      LatLng(lat, lng),
    );
    if (meters <= km * 1000) {
      near.add((slot: slot, km: meters / 1000));
    }
  }
  near.sort((a, b) => a.km.compareTo(b.km));
  return near;
});

/// A dive package or voucher the diver can spend on a booking.
class DiverCredit {
  const DiverCredit({
    required this.id,
    required this.label,
    required this.kind,
    required this.divesTotal,
    required this.divesUsed,
    this.operatorId,
    this.expiresAt,
  });

  final String id;
  final String label;
  final String kind;
  final int divesTotal;
  final int divesUsed;
  final String? operatorId;
  final DateTime? expiresAt;

  int get divesLeft => (divesTotal - divesUsed).clamp(0, divesTotal);

  bool get usable {
    if (divesLeft < 1) return false;
    final expires = expiresAt;
    if (expires == null) return true;
    // `expires_at` is a date: still usable through that day.
    return !expires.isBefore(DateTime.now());
  }

  factory DiverCredit.fromJson(Map<String, dynamic> json) => DiverCredit(
        id: json['id'] as String,
        label: json['label'] as String? ?? 'Package',
        kind: json['kind'] as String? ?? 'package',
        divesTotal: (json['dives_total'] as num?)?.toInt() ?? 0,
        divesUsed: (json['dives_used'] as num?)?.toInt() ?? 0,
        operatorId: json['operator_id'] as String?,
        expiresAt: DateTime.tryParse(json['expires_at'] as String? ?? ''),
      );
}

/// The diver's spendable packages and vouchers.
final myCreditsProvider = FutureProvider<List<DiverCredit>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final me = client.auth.currentUser?.id;
  if (me == null) return const [];
  final data = await client
      .from('diver_credits')
      .select()
      .eq('user_id', me)
      .order('created_at', ascending: false);
  return (data as List)
      .cast<Map<String, dynamic>>()
      .map(DiverCredit.fromJson)
      .toList();
});

/// Claim a centre's code. Throws the RPC's message when it is used or expired.
Future<String> redeemCreditCode(String code) async {
  final client = supabase;
  final me = client.auth.currentUser?.id;
  if (me == null) throw StateError('Sign in to redeem a code');
  final data = await client.rpc<dynamic>(
    'redeem_credit_code',
    params: {'p_code': code.trim()},
  );
  final map = (data as Map).cast<String, dynamic>();
  final error = map['error'] as String?;
  if (error != null) throw StateError(error);
  return map['label'] as String? ?? 'Package';
}
