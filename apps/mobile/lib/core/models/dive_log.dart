import '../utils/json_utils.dart';
import 'enums.dart';
import 'training.dart';

class DiveLog {
  const DiveLog({
    required this.id,
    required this.userId,
    this.diveSiteId,
    this.siteName,
    this.operatorId,
    this.loggedByOperatorId,
    required this.diveDate,
    this.diveNumber,
    this.diveType = DiveType.scuba,
    this.entryTime,
    this.exitTime,
    this.entryLat,
    this.entryLng,
    this.exitLat,
    this.exitLng,
    required this.maxDepthM,
    this.avgDepthM,
    required this.durationMin,
    this.waterTempSurfaceC,
    this.waterTempBottomC,
    this.visibilityM,
    this.currentStrength,
    this.surgeStrength,
    this.waterEntry,
    this.waterType,
    this.bodyOfWater,
    this.airTempC,
    this.sky,
    this.windStrength,
    this.swellM,
    this.suitType,
    this.weightKg,
    this.weightFeel,
    this.gearItemIds = const [],
    this.tankStartBar,
    this.tankEndBar,
    this.tankSizeL,
    this.cylinderMaterial,
    required this.gasMix,
    this.o2Pct,
    this.n2Pct,
    this.hePct,
    this.buddyName,
    this.notes,
    this.rating,
    this.logKind = LogKind.recreational,
    this.trainingCourseId,
    this.syncedAt,
    this.verifiedAt,
    this.mediaUrls = const [],
    this.mediaTimes = const [],
    this.profileSamples = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String? diveSiteId;

  /// The site's name, present only when the row was read with the
  /// `dive_sites(name)` embed (list/detail reads). Never written back.
  final String? siteName;
  final String? operatorId;

  /// Set when a centre entered this dive itself, in its own name, instead of
  /// the diver typing it. The dive arrives already verified.
  final String? loggedByOperatorId;
  final DateTime diveDate;
  final int? diveNumber;
  final DiveType diveType;
  final DateTime? entryTime;
  final DateTime? exitTime;

  /// GPS taken at the start and at the end of the dive. They are what places
  /// the entry and exit markers on a site nobody has briefed yet.
  final double? entryLat;
  final double? entryLng;
  final double? exitLat;
  final double? exitLng;
  final double maxDepthM;
  final double? avgDepthM;
  final int durationMin;
  final double? waterTempSurfaceC;
  final double? waterTempBottomC;
  final double? visibilityM;
  final CurrentStrength? currentStrength;
  final SurgeStrength? surgeStrength;
  final WaterEntry? waterEntry;
  final WaterType? waterType;
  final BodyOfWater? bodyOfWater;
  final double? airTempC;
  final SkyCondition? sky;
  final WindStrength? windStrength;
  final double? swellM;
  final SuitType? suitType;
  final double? weightKg;
  final WeightFeel? weightFeel;
  final List<String> gearItemIds;
  final double? tankStartBar;
  final double? tankEndBar;
  final double? tankSizeL;
  final CylinderMaterial? cylinderMaterial;
  final GasMix gasMix;
  final double? o2Pct;
  final double? n2Pct;
  final double? hePct;
  final String? buddyName;
  final String? notes;
  final int? rating;
  final LogKind logKind;
  final String? trainingCourseId;
  final DateTime? syncedAt;

  /// Set when a dive centre confirmed this dive happened on its trip.
  final DateTime? verifiedAt;
  final List<String> mediaUrls;

  /// Minutes from entry for each [mediaUrls] entry, index-aligned; null where
  /// the diver has not placed the photo on the profile.
  final List<int?> mediaTimes;
  final List<Map<String, dynamic>> profileSamples;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory DiveLog.fromJson(Map<String, dynamic> json) => DiveLog(
        id: json['id'] as String,
        userId: json['user_id'] as String,
        diveSiteId: json['dive_site_id'] as String?,
        siteName: (json['dive_sites'] as Map<String, dynamic>?)?['name'] as String?,
        operatorId: json['operator_id'] as String?,
        loggedByOperatorId: json['logged_by_operator_id'] as String?,
        diveDate: DateTime.parse(json['dive_date'] as String),
        diveNumber: parseInt(json['dive_number']),
        diveType: DiveTypeX.fromDb(json['dive_type'] as String?),
        entryTime: json['entry_time'] != null
            ? DateTime.parse(json['entry_time'] as String)
            : null,
        exitTime: json['exit_time'] != null
            ? DateTime.parse(json['exit_time'] as String)
            : null,
        entryLat: parseDouble(json['entry_lat']),
        entryLng: parseDouble(json['entry_lng']),
        exitLat: parseDouble(json['exit_lat']),
        exitLng: parseDouble(json['exit_lng']),
        maxDepthM: parseDouble(json['max_depth_m']) ?? 0,
        avgDepthM: parseDouble(json['avg_depth_m']),
        durationMin: parseInt(json['duration_min']) ?? 0,
        waterTempSurfaceC: parseDouble(json['water_temp_surface_c']),
        waterTempBottomC: parseDouble(json['water_temp_bottom_c']),
        visibilityM: parseDouble(json['visibility_m']),
        currentStrength:
            CurrentStrengthX.fromDb(json['current_strength'] as String?),
        surgeStrength:
            SurgeStrengthX.fromDb(json['surge_strength'] as String?),
        waterEntry: WaterEntryX.fromDb(json['water_entry'] as String?),
        waterType: WaterTypeX.fromDb(json['water_type'] as String?),
        bodyOfWater: BodyOfWaterX.fromDb(json['body_of_water'] as String?),
        airTempC: parseDouble(json['air_temp_c']),
        sky: SkyConditionX.fromDb(json['sky'] as String?),
        windStrength:
            WindStrengthX.fromDb(json['wind_strength'] as String?),
        swellM: parseDouble(json['swell_m']),
        suitType: SuitTypeX.fromDb(json['suit_type'] as String?),
        weightKg: parseDouble(json['weight_kg']),
        weightFeel: WeightFeelX.fromDb(json['weight_feel'] as String?),
        gearItemIds:
            (json['gear_item_ids'] as List<dynamic>? ?? [])
                .map((e) => e as String)
                .toList(),
        tankStartBar: parseDouble(json['tank_start_bar']),
        tankEndBar: parseDouble(json['tank_end_bar']),
        tankSizeL: parseDouble(json['tank_size_l']),
        cylinderMaterial:
            CylinderMaterialX.fromDb(json['cylinder_material'] as String?),
        gasMix: GasMixX.fromDb(json['gas_mix'] as String),
        o2Pct: parseDouble(json['o2_pct']),
        n2Pct: parseDouble(json['n2_pct']),
        hePct: parseDouble(json['he_pct']),
        buddyName: json['buddy_name'] as String?,
        notes: json['notes'] as String?,
        rating: parseInt(json['rating']),
        logKind: LogKindX.fromDb(json['log_kind'] as String?),
        trainingCourseId: json['training_course_id'] as String?,
        syncedAt: json['synced_at'] != null
            ? DateTime.parse(json['synced_at'] as String)
            : null,
        verifiedAt: json['verified_at'] != null
            ? DateTime.parse(json['verified_at'] as String)
            : null,
        mediaUrls: (json['media_urls'] as List<dynamic>? ?? [])
            .map((e) => e as String)
            .toList(),
        mediaTimes: (json['media_times'] as List<dynamic>? ?? [])
            .map((e) => (e as num?)?.toInt())
            .toList(),
        profileSamples: (json['profile_samples'] as List<dynamic>? ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
        createdAt: DateTime.parse(json['created_at'] as String),
        updatedAt: DateTime.parse(json['updated_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'dive_site_id': diveSiteId,
        'operator_id': operatorId,
        'dive_date':
            '${diveDate.year.toString().padLeft(4, '0')}-${diveDate.month.toString().padLeft(2, '0')}-${diveDate.day.toString().padLeft(2, '0')}',
        'dive_number': diveNumber,
        'dive_type': diveType.dbValue,
        'entry_time': entryTime?.toIso8601String(),
        'exit_time': exitTime?.toIso8601String(),
        'entry_lat': entryLat,
        'entry_lng': entryLng,
        'exit_lat': exitLat,
        'exit_lng': exitLng,
        'max_depth_m': maxDepthM,
        'avg_depth_m': avgDepthM,
        'duration_min': durationMin,
        'water_temp_surface_c': waterTempSurfaceC,
        'water_temp_bottom_c': waterTempBottomC,
        'visibility_m': visibilityM,
        'current_strength': currentStrength?.dbValue,
        'air_temp_c': airTempC,
        'sky': sky?.dbValue,
        'wind_strength': windStrength?.dbValue,
        'swell_m': swellM,
        'suit_type': suitType?.dbValue,
        'weight_kg': weightKg,
        'gear_item_ids': gearItemIds,
        'tank_start_bar': tankStartBar,
        'tank_end_bar': tankEndBar,
        'tank_size_l': tankSizeL,
        'gas_mix': gasMix.dbValue,
        'buddy_name': buddyName,
        'notes': notes,
        'rating': rating,
        'log_kind': logKind.dbValue,
        'training_course_id': trainingCourseId,
        'synced_at': syncedAt?.toIso8601String(),
        'verified_at': verifiedAt?.toIso8601String(),
        'media_urls': mediaUrls,
        'media_times': mediaTimes,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };
}
