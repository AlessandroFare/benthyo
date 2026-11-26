import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/supabase/supabase_client.dart';

class CertCardRecord {
  const CertCardRecord({
    this.agency,
    this.certLevel,
    this.certNumber,
    this.expiryDate,
  });

  final String? agency;
  final String? certLevel;
  final String? certNumber;
  final DateTime? expiryDate;

  factory CertCardRecord.fromJson(Map<String, dynamic> json) {
    return CertCardRecord(
      agency: json['agency'] as String?,
      certLevel: json['cert_level'] as String?,
      certNumber: json['cert_number'] as String?,
      expiryDate: DateTime.tryParse(json['expiry_date']?.toString() ?? ''),
    );
  }
}

final certCardsProvider = FutureProvider<List<CertCardRecord>>((ref) async {
  final token =
      ref.watch(supabaseClientProvider).auth.currentSession?.accessToken;
  if (token == null) return const [];

  final response = await http.get(
    Uri.parse('${ApiConfig.baseUrl}/cert-cards'),
    headers: {'Authorization': 'Bearer $token'},
  );
  if (response.statusCode >= 400) {
    throw Exception('Could not load certifications (${response.statusCode})');
  }

  final decoded = jsonDecode(response.body);
  final rows = decoded is List
      ? decoded
      : (decoded as Map<String, dynamic>)['data'] as List? ?? const [];
  return rows
      .whereType<Map<String, dynamic>>()
      .map(CertCardRecord.fromJson)
      .toList();
});
