import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/supabase_client.dart';

/// Departures and bookings are read straight from Supabase (RLS scopes both
/// tables): the read used to go through the API, whose free host sleeps after
/// ~15 minutes, so the "Upcoming trips" row spun for a minute before showing
/// "no trips". Writes still go through the API, which owns `book_slot` and the
/// Stripe path.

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
        'dive_site:dive_sites(id, name, slug, location)',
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
        '*, slot:booking_slots(*, dive_site:dive_sites(id, name, slug)), '
        'operator:operators(id, slug, name)',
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
