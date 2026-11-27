enum CertLevel { none, ow, aow, rescue, divemaster, instructor }

enum CertAgency { none, padi, ssi, raid, cmas, sdi, other }

enum SiteDifficulty { beginner, intermediate, advanced, technical }

enum SiteType { reef, wall, wreck, cave, pinnacle, muck, other }

enum AccessType { shore, boat, liveaboard }

enum ConservationStatus { lc, nt, vu, en, cr, dd, ne }

enum ConfidenceLevel { uncertain, likely, certain }

enum CurrentStrength { none, light, moderate, strong }

enum GasMix { air, nitrox32, nitrox36, nitrox40, enriched, trimix, rebreather }

enum DiveType { scuba, snorkel, freedive }

/// What the sky was doing above water (migration 077).
enum SkyCondition { clear, partlyCloudy, overcast, rain, fog }

/// Wind above water, same four steps as [CurrentStrength] (migration 077).
enum WindStrength { none, light, moderate, strong }

/// What the diver was wearing (migration 077).
enum SuitType { none, shorty, wetsuit3mm, wetsuit5mm, wetsuit7mm, semidry, drysuit }

/// How the diver got in the water on this dive (migration 097). The site has
/// its own access_type; this is what was actually done that day.
enum WaterEntry { shore, boat, liveaboard, other }

/// Salt or fresh water (migration 097).
enum WaterType { salt, fresh }

/// The kind of water body dived (migration 097).
enum BodyOfWater { ocean, sea, lake, quarry, river, spring, other }

/// Back-and-forth water movement, distinct from [CurrentStrength] which is the
/// flow carrying the diver along (migration 097).
enum SurgeStrength { light, moderate, strong }

/// Whether the lead carried felt right (migration 097).
enum WeightFeel { light, good, heavy }

/// What the cylinder was made of (migration 097).
enum CylinderMaterial { steel, aluminum, other }

enum OperatorType { diveCenter, liveaboard, resort }

enum OperatorRole { owner, admin, staff }

enum SubscriptionTier { free, starter, pro }

enum SubscriptionStatus { active, pastDue, canceled, trialing }

enum BadgeCriteriaType { diveCount, speciesCount, siteCount, region, manual }

enum SightingSource { user, gbif, obis, inaturalist, manual }

extension CertLevelX on CertLevel {
  String get dbValue => switch (this) {
        CertLevel.none => 'none',
        CertLevel.ow => 'OW',
        CertLevel.aow => 'AOW',
        CertLevel.rescue => 'Rescue',
        CertLevel.divemaster => 'Divemaster',
        CertLevel.instructor => 'Instructor',
      };

  /// Snorkellers, freedivers and partners have no certification; say so
  /// instead of printing the stored value.
  String get label => this == CertLevel.none ? 'Not certified' : dbValue;

  static CertLevel fromDb(String value) => CertLevel.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => CertLevel.ow,
      );
}

extension CertAgencyX on CertAgency {
  String get dbValue => switch (this) {
        CertAgency.other => 'other',
        CertAgency.none => 'none',
        _ => name.toUpperCase(),
      };

  static CertAgency fromDb(String value) {
    if (value == 'other') return CertAgency.other;
    return CertAgency.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => CertAgency.padi,
    );
  }
}

extension SiteDifficultyX on SiteDifficulty {
  String get dbValue => name;

  String get label => switch (this) {
        SiteDifficulty.beginner => 'Beginner',
        SiteDifficulty.intermediate => 'Intermediate',
        SiteDifficulty.advanced => 'Advanced',
        SiteDifficulty.technical => 'Technical',
      };

  static SiteDifficulty fromDb(String value) =>
      SiteDifficulty.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => SiteDifficulty.beginner,
      );
}

extension SiteTypeX on SiteType {
  String get dbValue => name;

  String get label => switch (this) {
        SiteType.reef => 'Reef',
        SiteType.wall => 'Wall',
        SiteType.wreck => 'Wreck',
        SiteType.cave => 'Cave',
        SiteType.pinnacle => 'Pinnacle',
        SiteType.muck => 'Muck',
        SiteType.other => 'Other',
      };

  static SiteType fromDb(String value) => SiteType.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => SiteType.other,
      );
}

extension AccessTypeX on AccessType {
  String get dbValue => name;

  String get label => switch (this) {
        AccessType.shore => 'Shore',
        AccessType.boat => 'Boat',
        AccessType.liveaboard => 'Liveaboard',
      };

  static AccessType fromDb(String value) => AccessType.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => AccessType.shore,
      );
}

extension ConservationStatusX on ConservationStatus {
  String get dbValue => name.toUpperCase();

  static ConservationStatus? fromDb(String? value) {
    if (value == null) return null;
    return ConservationStatus.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => ConservationStatus.ne,
    );
  }
}

extension ConfidenceLevelX on ConfidenceLevel {
  String get dbValue => name;

  String get label => switch (this) {
        ConfidenceLevel.uncertain => 'Uncertain',
        ConfidenceLevel.likely => 'Likely',
        ConfidenceLevel.certain => 'Certain',
      };

  static ConfidenceLevel fromDb(String value) =>
      ConfidenceLevel.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => ConfidenceLevel.likely,
      );
}

extension CurrentStrengthX on CurrentStrength {
  String get dbValue => name;

  String get label => switch (this) {
        CurrentStrength.none => 'None',
        CurrentStrength.light => 'Light',
        CurrentStrength.moderate => 'Moderate',
        CurrentStrength.strong => 'Strong',
      };

  static CurrentStrength? fromDb(String? value) {
    if (value == null) return null;
    return CurrentStrength.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => CurrentStrength.none,
    );
  }
}

extension GasMixX on GasMix {
  String get dbValue => switch (this) {
        GasMix.air => 'air',
        GasMix.nitrox32 => 'nitrox32',
        GasMix.nitrox36 => 'nitrox36',
        GasMix.nitrox40 => 'nitrox40',
        GasMix.enriched => 'enriched',
        GasMix.trimix => 'trimix',
        GasMix.rebreather => 'rebreather',
      };

  String get label => switch (this) {
        GasMix.air => 'Air',
        GasMix.nitrox32 => 'Nitrox 32',
        GasMix.nitrox36 => 'Nitrox 36',
        GasMix.nitrox40 => 'Nitrox 40',
        GasMix.enriched => 'Enriched air',
        GasMix.trimix => 'Trimix',
        GasMix.rebreather => 'Rebreather',
      };

  static GasMix fromDb(String value) => GasMix.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => GasMix.air,
      );
}

extension DiveTypeX on DiveType {
  String get dbValue => name;

  String get label => switch (this) {
        DiveType.scuba => 'Scuba',
        DiveType.snorkel => 'Snorkel',
        DiveType.freedive => 'Freedive',
      };

  /// Rows logged before the column existed, and offline payloads queued
  /// before it, are scuba.
  static DiveType fromDb(String? value) => DiveType.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => DiveType.scuba,
      );
}

extension OperatorTypeX on OperatorType {
  String get dbValue => switch (this) {
        OperatorType.diveCenter => 'dive_center',
        OperatorType.liveaboard => 'liveaboard',
        OperatorType.resort => 'resort',
      };

  String get label => switch (this) {
        OperatorType.diveCenter => 'Dive center',
        OperatorType.liveaboard => 'Liveaboard',
        OperatorType.resort => 'Resort',
      };

  static OperatorType fromDb(String value) => OperatorType.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => OperatorType.diveCenter,
      );
}

extension SubscriptionTierX on SubscriptionTier {
  String get dbValue => name;

  static SubscriptionTier fromDb(String value) =>
      SubscriptionTier.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => SubscriptionTier.free,
      );
}

extension SubscriptionStatusX on SubscriptionStatus {
  String get dbValue => switch (this) {
        SubscriptionStatus.pastDue => 'past_due',
        _ => name,
      };

  static SubscriptionStatus fromDb(String value) =>
      SubscriptionStatus.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => SubscriptionStatus.trialing,
      );
}

extension BadgeCriteriaTypeX on BadgeCriteriaType {
  String get dbValue => switch (this) {
        BadgeCriteriaType.diveCount => 'dive_count',
        BadgeCriteriaType.speciesCount => 'species_count',
        BadgeCriteriaType.siteCount => 'site_count',
        BadgeCriteriaType.region => 'region',
        BadgeCriteriaType.manual => 'manual',
      };

  String get label => switch (this) {
        BadgeCriteriaType.diveCount => 'Dive count',
        BadgeCriteriaType.speciesCount => 'Species count',
        BadgeCriteriaType.siteCount => 'Site count',
        BadgeCriteriaType.region => 'Region',
        BadgeCriteriaType.manual => 'Manual',
      };

  static BadgeCriteriaType fromDb(String value) =>
      BadgeCriteriaType.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => BadgeCriteriaType.manual,
      );
}

extension SightingSourceX on SightingSource {
  String get dbValue => name;

  static SightingSource fromDb(String value) =>
      SightingSource.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => SightingSource.user,
      );
}

extension SkyConditionX on SkyCondition {
  String get dbValue => switch (this) {
        SkyCondition.clear => 'clear',
        SkyCondition.partlyCloudy => 'partly_cloudy',
        SkyCondition.overcast => 'overcast',
        SkyCondition.rain => 'rain',
        SkyCondition.fog => 'fog',
      };

  String get label => switch (this) {
        SkyCondition.clear => 'Clear',
        SkyCondition.partlyCloudy => 'Partly cloudy',
        SkyCondition.overcast => 'Overcast',
        SkyCondition.rain => 'Rain',
        SkyCondition.fog => 'Fog',
      };

  static SkyCondition? fromDb(String? value) {
    if (value == null) return null;
    return SkyCondition.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => SkyCondition.clear,
    );
  }
}

extension WindStrengthX on WindStrength {
  String get dbValue => name;

  String get label => switch (this) {
        WindStrength.none => 'None',
        WindStrength.light => 'Light',
        WindStrength.moderate => 'Moderate',
        WindStrength.strong => 'Strong',
      };

  static WindStrength? fromDb(String? value) {
    if (value == null) return null;
    return WindStrength.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => WindStrength.none,
    );
  }
}

extension SuitTypeX on SuitType {
  String get dbValue => switch (this) {
        SuitType.none => 'none',
        SuitType.shorty => 'shorty',
        SuitType.wetsuit3mm => 'wetsuit_3mm',
        SuitType.wetsuit5mm => 'wetsuit_5mm',
        SuitType.wetsuit7mm => 'wetsuit_7mm',
        SuitType.semidry => 'semidry',
        SuitType.drysuit => 'drysuit',
      };

  String get label => switch (this) {
        SuitType.none => 'No suit',
        SuitType.shorty => 'Shorty',
        SuitType.wetsuit3mm => 'Wetsuit 3 mm',
        SuitType.wetsuit5mm => 'Wetsuit 5 mm',
        SuitType.wetsuit7mm => 'Wetsuit 7 mm',
        SuitType.semidry => 'Semidry',
        SuitType.drysuit => 'Drysuit',
      };

  static SuitType? fromDb(String? value) {
    if (value == null) return null;
    return SuitType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => SuitType.none,
    );
  }
}

extension WaterEntryX on WaterEntry {
  String get dbValue => name;

  String get label => switch (this) {
        WaterEntry.shore => 'Shore',
        WaterEntry.boat => 'Boat',
        WaterEntry.liveaboard => 'Liveaboard',
        WaterEntry.other => 'Other',
      };

  static WaterEntry? fromDb(String? value) {
    if (value == null) return null;
    return WaterEntry.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => WaterEntry.other,
    );
  }
}

extension WaterTypeX on WaterType {
  String get dbValue => name;

  String get label => switch (this) {
        WaterType.salt => 'Salt',
        WaterType.fresh => 'Fresh',
      };

  static WaterType? fromDb(String? value) {
    if (value == null) return null;
    return WaterType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => WaterType.salt,
    );
  }
}

extension BodyOfWaterX on BodyOfWater {
  String get dbValue => name;

  String get label => switch (this) {
        BodyOfWater.ocean => 'Ocean',
        BodyOfWater.sea => 'Sea',
        BodyOfWater.lake => 'Lake',
        BodyOfWater.quarry => 'Quarry',
        BodyOfWater.river => 'River',
        BodyOfWater.spring => 'Spring',
        BodyOfWater.other => 'Other',
      };

  static BodyOfWater? fromDb(String? value) {
    if (value == null) return null;
    return BodyOfWater.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => BodyOfWater.other,
    );
  }
}

extension SurgeStrengthX on SurgeStrength {
  String get dbValue => name;

  String get label => switch (this) {
        SurgeStrength.light => 'Light',
        SurgeStrength.moderate => 'Moderate',
        SurgeStrength.strong => 'Strong',
      };

  static SurgeStrength? fromDb(String? value) {
    if (value == null) return null;
    return SurgeStrength.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => SurgeStrength.light,
    );
  }
}

extension WeightFeelX on WeightFeel {
  String get dbValue => name;

  String get label => switch (this) {
        WeightFeel.light => 'Light',
        WeightFeel.good => 'Good',
        WeightFeel.heavy => 'Heavy',
      };

  static WeightFeel? fromDb(String? value) {
    if (value == null) return null;
    return WeightFeel.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => WeightFeel.good,
    );
  }
}

extension CylinderMaterialX on CylinderMaterial {
  String get dbValue => switch (this) {
        CylinderMaterial.steel => 'steel',
        CylinderMaterial.aluminum => 'aluminum',
        CylinderMaterial.other => 'other',
      };

  String get label => switch (this) {
        CylinderMaterial.steel => 'Steel',
        CylinderMaterial.aluminum => 'Aluminum',
        CylinderMaterial.other => 'Other',
      };

  static CylinderMaterial? fromDb(String? value) {
    if (value == null) return null;
    return CylinderMaterial.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => CylinderMaterial.other,
    );
  }
}
