import 'package:latlong2/latlong.dart';

import '../utils/geo_utils.dart';
import '../utils/json_utils.dart';
import 'enums.dart';

/// Lifecycle of a diver-proposed dive site. Only [approved] submissions have
/// become rows in `dive_sites`.
enum SiteSubmissionStatus { open, approved, rejected }

extension SiteSubmissionStatusX on SiteSubmissionStatus {
  String get label => switch (this) {
        SiteSubmissionStatus.open => 'In review',
        SiteSubmissionStatus.approved => 'Approved',
        SiteSubmissionStatus.rejected => 'Rejected',
      };

  static SiteSubmissionStatus fromDb(String value) =>
      SiteSubmissionStatus.values.firstWhere(
        (e) => e.name == value,
        orElse: () => SiteSubmissionStatus.open,
      );
}

/// A dive site a diver asked us to add, held for a moderator (migration 076).
class SiteSubmission {
  const SiteSubmission({
    required this.id,
    required this.name,
    required this.countryCode,
    this.region,
    this.description,
    required this.location,
    required this.depthMin,
    required this.depthMax,
    required this.difficulty,
    required this.siteType,
    required this.accessType,
    this.notes,
    required this.status,
    this.reviewNote,
    this.createdSiteId,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String countryCode;
  final String? region;
  final String? description;
  final LatLng location;
  final double depthMin;
  final double depthMax;
  final SiteDifficulty difficulty;
  final SiteType siteType;
  final AccessType accessType;
  final String? notes;
  final SiteSubmissionStatus status;
  final String? reviewNote;

  /// Set once a moderator approves it, pointing at the new dive site.
  final String? createdSiteId;
  final DateTime createdAt;

  factory SiteSubmission.fromJson(Map<String, dynamic> json) {
    return SiteSubmission(
      id: json['id'] as String,
      name: json['name'] as String,
      countryCode: json['country_code'] as String,
      region: json['region'] as String?,
      description: json['description'] as String?,
      location: parseGeography(json['location']) ?? const LatLng(0, 0),
      depthMin: parseDouble(json['depth_min']) ?? 0,
      depthMax: parseDouble(json['depth_max']) ?? 0,
      difficulty: SiteDifficultyX.fromDb(json['difficulty'] as String),
      siteType: SiteTypeX.fromDb(json['site_type'] as String),
      accessType: AccessTypeX.fromDb(json['access_type'] as String),
      notes: json['notes'] as String?,
      status: SiteSubmissionStatusX.fromDb(json['status'] as String),
      reviewNote: json['review_note'] as String?,
      createdSiteId: json['created_site_id'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}
