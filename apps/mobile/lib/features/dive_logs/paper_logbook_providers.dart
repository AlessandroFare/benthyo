import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_client.dart';

/// The dives a diver already has on paper, before Benthyo. Added to the logged
/// dives for the running total, and used to seed the next dive number so a
/// diver with a full paper book never retypes a count.
class PaperLogbook {
  const PaperLogbook({this.priorDives = 0, this.priorBottomTimeMinutes = 0});

  final int priorDives;
  final int priorBottomTimeMinutes;

  bool get isEmpty => priorDives == 0 && priorBottomTimeMinutes == 0;

  static const empty = PaperLogbook();

  factory PaperLogbook.fromJson(Map<String, dynamic> json) => PaperLogbook(
        priorDives: (json['prior_dive_count'] as num?)?.toInt() ?? 0,
        priorBottomTimeMinutes:
            (json['prior_bottom_time_minutes'] as num?)?.toInt() ?? 0,
      );
}

final paperLogbookProvider = FutureProvider<PaperLogbook>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final userId = client.auth.currentUser?.id;
  if (userId == null) return PaperLogbook.empty;
  final row = await client
      .from('users')
      .select('prior_dive_count, prior_bottom_time_minutes')
      .eq('id', userId)
      .maybeSingle();
  return row == null
      ? PaperLogbook.empty
      : PaperLogbook.fromJson(Map<String, dynamic>.from(row as Map));
});

final paperLogbookRepositoryProvider = Provider<PaperLogbookRepository>(
  (ref) => PaperLogbookRepository(ref.watch(supabaseClientProvider), ref),
);

class PaperLogbookRepository {
  PaperLogbookRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  Future<void> save({
    required int priorDives,
    required int priorBottomTimeMinutes,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    await _client.from('users').update({
      'prior_dive_count': priorDives < 0 ? 0 : priorDives,
      'prior_bottom_time_minutes':
          priorBottomTimeMinutes < 0 ? 0 : priorBottomTimeMinutes,
    }).eq('id', userId);
    _ref.invalidate(paperLogbookProvider);
  }
}
