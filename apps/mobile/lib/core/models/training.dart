import '../utils/json_utils.dart';

DateTime? _date(dynamic value) =>
    value == null ? null : DateTime.tryParse(value as String);

/// Whether a logged dive is an ordinary dive or one that counts toward a
/// course (migration 098). "Draft" is not a kind: a draft is simply a log that
/// has not reached an account yet.
enum LogKind { recreational, training }

extension LogKindX on LogKind {
  String get dbValue => name;

  String get label => switch (this) {
        LogKind.recreational => 'Recreational',
        LogKind.training => 'Training',
      };

  static LogKind fromDb(String? value) => LogKind.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => LogKind.recreational,
      );
}

enum VerificationStatus { pending, verified, resubmit }

extension VerificationStatusX on VerificationStatus {
  String get dbValue => name;

  String get label => switch (this) {
        VerificationStatus.pending => 'Pending',
        VerificationStatus.verified => 'Verified',
        VerificationStatus.resubmit => 'Resubmit',
      };

  static VerificationStatus fromDb(String? value) =>
      VerificationStatus.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => VerificationStatus.pending,
      );
}

/// A course the diver can count a training dive toward. Agency-neutral: the
/// seed uses the vocabulary every agency shares, not PADI's course copy.
class TrainingCourse {
  const TrainingCourse({
    required this.id,
    required this.slug,
    required this.name,
    this.certLevel,
    this.sortOrder = 100,
  });

  final String id;
  final String slug;
  final String name;
  final String? certLevel;
  final int sortOrder;

  factory TrainingCourse.fromJson(Map<String, dynamic> json) => TrainingCourse(
        id: json['id'] as String,
        slug: json['slug'] as String,
        name: json['name'] as String,
        certLevel: json['cert_level'] as String?,
        sortOrder: parseInt(json['sort_order']) ?? 100,
      );
}

class TrainingSkill {
  const TrainingSkill({
    required this.id,
    required this.courseId,
    required this.name,
    this.sortOrder = 100,
  });

  final String id;
  final String courseId;
  final String name;
  final int sortOrder;

  factory TrainingSkill.fromJson(Map<String, dynamic> json) => TrainingSkill(
        id: json['id'] as String,
        courseId: json['course_id'] as String,
        name: json['name'] as String,
        sortOrder: parseInt(json['sort_order']) ?? 100,
      );
}

/// A skill the diver ticked on the create form, before it has an id: what
/// [TrainingRepository.saveSkills] writes as a `dive_log_skills` row.
class DiveLogSkillInput {
  const DiveLogSkillInput({
    this.skillId,
    required this.name,
    this.completed = false,
  });

  final String? skillId;
  final String name;
  final bool completed;
}

/// A skill ticked (or not) on one training dive. The name is denormalised so
/// the log still reads right if the course skill is later renamed or removed.
class DiveLogSkill {
  const DiveLogSkill({
    required this.id,
    required this.diveLogId,
    this.skillId,
    required this.skillName,
    this.completed = false,
    this.position = 0,
  });

  final String id;
  final String diveLogId;
  final String? skillId;
  final String skillName;
  final bool completed;
  final int position;

  factory DiveLogSkill.fromJson(Map<String, dynamic> json) => DiveLogSkill(
        id: json['id'] as String,
        diveLogId: json['dive_log_id'] as String,
        skillId: json['skill_id'] as String?,
        skillName: json['skill_name'] as String,
        completed: json['completed'] as bool? ?? false,
        position: parseInt(json['position']) ?? 0,
      );
}

class DiveLogVerification {
  const DiveLogVerification({
    required this.id,
    required this.diveLogId,
    required this.status,
    required this.token,
    this.verifierName,
    this.instructorNumber,
    this.note,
    this.requestedAt,
    this.verifiedAt,
  });

  final String id;
  final String diveLogId;
  final VerificationStatus status;
  final String token;
  final String? verifierName;
  final String? instructorNumber;
  final String? note;
  final DateTime? requestedAt;
  final DateTime? verifiedAt;

  factory DiveLogVerification.fromJson(Map<String, dynamic> json) =>
      DiveLogVerification(
        id: json['id'] as String,
        diveLogId: json['dive_log_id'] as String,
        status: VerificationStatusX.fromDb(json['status'] as String?),
        token: json['token'] as String,
        verifierName: json['verifier_name'] as String?,
        instructorNumber: json['instructor_number'] as String?,
        note: json['note'] as String?,
        requestedAt: _date(json['requested_at']),
        verifiedAt: _date(json['verified_at']),
      );
}

class VerificationSkill {
  const VerificationSkill({required this.name, required this.completed});

  final String name;
  final bool completed;

  factory VerificationSkill.fromJson(Map<String, dynamic> json) =>
      VerificationSkill(
        name: json['name'] as String? ?? '',
        completed: json['completed'] as bool? ?? false,
      );
}

/// What an instructor sees after scanning a diver's code, before confirming.
class VerificationPreview {
  const VerificationPreview({
    required this.status,
    required this.diveLogId,
    this.diveNumber,
    this.diveDate,
    this.maxDepthM,
    this.durationMin,
    this.courseName,
    this.diverName,
    this.skills = const [],
  });

  final VerificationStatus status;
  final String diveLogId;
  final int? diveNumber;
  final DateTime? diveDate;
  final double? maxDepthM;
  final int? durationMin;
  final String? courseName;
  final String? diverName;
  final List<VerificationSkill> skills;

  factory VerificationPreview.fromJson(Map<String, dynamic> json) =>
      VerificationPreview(
        status: VerificationStatusX.fromDb(json['status'] as String?),
        diveLogId: json['dive_log_id'] as String,
        diveNumber: parseInt(json['dive_number']),
        diveDate: _date(json['dive_date']),
        maxDepthM: parseDouble(json['max_depth_m']),
        durationMin: parseInt(json['duration_min']),
        courseName: json['course_name'] as String?,
        diverName: json['diver_name'] as String?,
        skills: (json['skills'] as List<dynamic>? ?? [])
            .map((e) => VerificationSkill.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}