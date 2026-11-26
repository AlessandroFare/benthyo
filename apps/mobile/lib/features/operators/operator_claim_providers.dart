import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_client.dart';

/// Claiming a centre that is already in the directory. Written and read
/// straight from Supabase: RLS (migration 078) lets a diver file only their own
/// open claim and read only their own rows, and a claim grants nothing until a
/// moderator approves it — so the insert needs no API round-trip.
class OperatorClaim {
  const OperatorClaim({required this.status, this.reviewNote});

  final String status;
  final String? reviewNote;

  bool get isOpen => status == 'open';
  bool get isRejected => status == 'rejected';

  factory OperatorClaim.fromJson(Map<String, dynamic> json) => OperatorClaim(
        status: json['status'] as String? ?? 'open',
        reviewNote: json['review_note'] as String?,
      );
}

class OperatorClaimsRepository {
  OperatorClaimsRepository(this._client);

  final SupabaseClient _client;

  /// Whether the signed-in diver already works at this centre. RLS shows a
  /// member their own row and nobody else's, so a miss means "not mine".
  Future<bool> isMember(String operatorId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return false;
    final rows = await _client
        .from('operator_users')
        .select('user_id')
        .eq('operator_id', operatorId)
        .eq('user_id', userId)
        .limit(1);
    return (rows as List).isNotEmpty;
  }

  /// The diver's most recent claim on this centre, if any.
  Future<OperatorClaim?> latestClaim(String operatorId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;
    final rows = await _client
        .from('operator_claims')
        .select('status, review_note')
        .eq('operator_id', operatorId)
        .eq('claimant_id', userId)
        .order('created_at', ascending: false)
        .limit(1);
    final list = (rows as List).cast<Map<String, dynamic>>();
    return list.isEmpty ? null : OperatorClaim.fromJson(list.first);
  }

  Future<void> submit({
    required String operatorId,
    required String roleTitle,
    String? fullName,
    String? email,
    String? phone,
    String? evidence,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('Sign in to claim a listing');
    }
    await _client.from('operator_claims').insert({
      'operator_id': operatorId,
      'claimant_id': userId,
      'role_title': roleTitle,
      'full_name': fullName,
      'email': email,
      'phone': phone,
      'evidence': evidence,
    });
  }
}

final operatorClaimsRepositoryProvider = Provider<OperatorClaimsRepository>(
  (ref) => OperatorClaimsRepository(ref.watch(supabaseClientProvider)),
);

final operatorMembershipProvider = FutureProvider.family<bool, String>(
  (ref, operatorId) =>
      ref.watch(operatorClaimsRepositoryProvider).isMember(operatorId),
);

final myOperatorClaimProvider = FutureProvider.family<OperatorClaim?, String>(
  (ref, operatorId) =>
      ref.watch(operatorClaimsRepositoryProvider).latestClaim(operatorId),
);
