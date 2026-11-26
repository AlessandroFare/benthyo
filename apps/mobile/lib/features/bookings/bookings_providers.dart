import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../core/config/api_config.dart';
import '../../core/supabase/supabase_client.dart';

/// Departures and bookings go through the API: the booking RPCs (`book_slot`,
/// `cancel_booking`) and the Stripe payment path live there.
///
/// A slot travels as the JSON the API returns, so the screens and the server
/// keep one shape instead of a model that has to track every column.

/// Departures a diver can join. `operatorId` narrows to one centre's trips;
/// null is the whole catalogue.
final availableSlotsProvider = FutureProvider.family<
    List<Map<String, dynamic>>, String?>((ref, operatorId) async {
  final token = ref.watch(supabaseClientProvider).auth.currentSession?.accessToken;
  final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
  final uri = Uri.parse('${ApiConfig.baseUrl}/public/slots').replace(
    queryParameters: {
      'from_date': today,
      if (operatorId != null) 'operator_id': operatorId,
    },
  );

  final res = await http.get(
    uri,
    headers: {if (token != null) 'Authorization': 'Bearer $token'},
  );
  if (res.statusCode != 200) {
    throw Exception('Failed to load departures (${res.statusCode})');
  }
  return (jsonDecode(res.body) as List<dynamic>).cast<Map<String, dynamic>>();
});

final myBookingsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final token = ref.watch(supabaseClientProvider).auth.currentSession?.accessToken;
  if (token == null) return const [];

  final res = await http.get(
    Uri.parse('${ApiConfig.baseUrl}/bookings'),
    headers: {'Authorization': 'Bearer $token'},
  );
  if (res.statusCode != 200) {
    throw Exception('Failed to load bookings (${res.statusCode})');
  }
  return (jsonDecode(res.body) as List<dynamic>).cast<Map<String, dynamic>>();
});
