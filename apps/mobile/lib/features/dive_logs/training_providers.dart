import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/models/training.dart';
import '../../core/supabase/supabase_client.dart';

/// The course catalogue, in the order the seed gave it (discover first,
/// instructor last). Public read: no account needed to browse.
final trainingCoursesProvider = FutureProvider<List<TrainingCourse>>((ref) async {
  final rows = await ref
      .watch(supabaseClientProvider)
      .from('training_courses')
      .select('id, slug, name, cert_level, sort_order')
      .order('sort_order', ascending: true);
  return (rows as List)
      .cast<Map<String, dynamic>>()
      .map(TrainingCourse.fromJson)
      .toList();
});

final trainingSkillsProvider =
    FutureProvider.family<List<TrainingSkill>, String>((ref, courseId) async {
  final rows = await ref
      .watch(supabaseClientProvider)
      .from('training_skills')
      .select('id, course_id, name, sort_order')
      .eq('course_id', courseId)
      .order('sort_order', ascending: true);
  return (rows as List)
      .cast<Map<String, dynamic>>()
      .map(TrainingSkill.fromJson)
      .toList();
});

final diveLogSkillsProvider =
    FutureProvider.family<List<DiveLogSkill>, String>((ref, logId) async {
  final rows = await ref
      .watch(supabaseClientProvider)
      .from('dive_log_skills')
      .select()
      .eq('dive_log_id', logId)
      .order('position', ascending: true);
  return (rows as List)
      .cast<Map<String, dynamic>>()
      .map(DiveLogSkill.fromJson)
      .toList();
});

/// Null when the dive has never been sent to an instructor.
final diveLogVerificationProvider =
    FutureProvider.family<DiveLogVerification?, String>((ref, logId) async {
  final row = await ref
      .watch(supabaseClientProvider)
      .from('dive_log_verifications')
      .select()
      .eq('dive_log_id', logId)
      .maybeSingle();
  return row == null ? null : DiveLogVerification.fromJson(row);
});

class TrainingRepository {
  TrainingRepository(this._client);

  final SupabaseClient _client;

  /// Replaces a dive's checklist. The skills are the diver's own record of
  /// what was practised, so a re-save is a full overwrite, not a merge.
  Future<void> saveSkills(String logId, List<DiveLogSkillInput> skills) async {
    await _client.from('dive_log_skills').delete().eq('dive_log_id', logId);
    if (skills.isEmpty) return;
    await _client.from('dive_log_skills').insert([
      for (var i = 0; i < skills.length; i++)
        {
          'dive_log_id': logId,
          'skill_id': skills[i].skillId,
          'skill_name': skills[i].name,
          'completed': skills[i].completed,
          'position': i,
        },
    ]);
  }

  /// Drops a verification request. A dive that is no longer a training dive
  /// must not leave a live QR token behind: whoever kept the old code could
  /// still mark it verified.
  Future<void> clearVerification(String logId) async {
    await _client.from('dive_log_verifications').delete().eq('dive_log_id', logId);
  }

  /// Creates the pending verification the first time; later calls return the
  /// existing row, because a dive is only ever waiting once.
  Future<DiveLogVerification> requestVerification(String logId) async {
    final existing = await _client
        .from('dive_log_verifications')
        .select()
        .eq('dive_log_id', logId)
        .maybeSingle();
    if (existing != null) return DiveLogVerification.fromJson(existing);

    final row = await _client
        .from('dive_log_verifications')
        .insert({'dive_log_id': logId, 'status': 'pending'})
        .select()
        .single();
    return DiveLogVerification.fromJson(row);
  }

  /// Addresses a pending request to the instructor whose diver card was
  /// scanned, so the dive lands with a named person instead of whoever scans
  /// it first (migration 112). Returns that instructor's name.
  Future<String> assignInstructor(String token, String username) async {
    final data = await _client.rpc<dynamic>(
      'set_verification_instructor',
      params: {'p_token': token, 'p_instructor_username': username},
    );
    final map = Map<String, dynamic>.from(data as Map);
    return map['verifier_name'] as String? ?? username;
  }

  Future<VerificationPreview?> previewByToken(String token) async {
    final data = await _client.rpc<dynamic>(
      'dive_verification_by_token',
      params: {'p_token': token},
    );
    if (data == null) return null;
    return VerificationPreview.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// The instructor confirms, or sends the dive back for another go.
  Future<void> confirm(
    String token, {
    required String instructorName,
    String? instructorNumber,
    VerificationStatus action = VerificationStatus.verified,
  }) async {
    await _client.rpc<dynamic>(
      'confirm_dive_verification',
      params: {
        'p_token': token,
        'p_instructor_name': instructorName,
        'p_instructor_number': instructorNumber,
        'p_action': action.dbValue,
      },
    );
  }

  /// The diver sends a returned log back to the instructor.
  Future<void> resubmit(String token) async {
    await _client.rpc<dynamic>(
      'resubmit_dive_verification',
      params: {'p_token': token},
    );
  }
}

final trainingRepositoryProvider = Provider<TrainingRepository>((ref) {
  return TrainingRepository(ref.watch(supabaseClientProvider));
});
