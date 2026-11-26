/// Aggregates from the `site_public_card` RPC: how much has been logged at a
/// site, and which species are seen there. Read-only, anon-safe.
class SitePublicCard {
  const SitePublicCard({
    required this.totalDives,
    required this.totalSpecies,
    required this.verifiedSightings,
    this.lastDiveAt,
    this.avgDepthM,
    this.avgVisibilityM,
    this.topSpecies = const [],
  });

  final int totalDives;
  final int totalSpecies;
  final int verifiedSightings;
  final DateTime? lastDiveAt;
  final double? avgDepthM;
  final double? avgVisibilityM;
  final List<SiteTopSpecies> topSpecies;

  factory SitePublicCard.fromJson(Map<String, dynamic> json) {
    final rawSpecies = json['top_species'];
    return SitePublicCard(
      totalDives: (json['total_dives'] as num?)?.toInt() ?? 0,
      totalSpecies: (json['total_species'] as num?)?.toInt() ?? 0,
      verifiedSightings: (json['verified_sightings'] as num?)?.toInt() ?? 0,
      lastDiveAt: switch (json['last_dive_at']) {
        final String raw => DateTime.tryParse(raw),
        _ => null,
      },
      avgDepthM: (json['avg_depth_m'] as num?)?.toDouble(),
      avgVisibilityM: (json['avg_visibility_m'] as num?)?.toDouble(),
      topSpecies: rawSpecies is List
          ? rawSpecies
              .whereType<Map<String, dynamic>>()
              .map(SiteTopSpecies.fromJson)
              .toList()
          : const [],
    );
  }
}

class SiteTopSpecies {
  const SiteTopSpecies({
    required this.commonName,
    required this.sightingCount,
    this.scientificName,
  });

  final String commonName;
  final String? scientificName;
  final int sightingCount;

  factory SiteTopSpecies.fromJson(Map<String, dynamic> json) => SiteTopSpecies(
        commonName: json['common_name'] as String? ??
            json['scientific_name'] as String? ??
            'Unknown species',
        scientificName: json['scientific_name'] as String?,
        sightingCount: (json['sighting_count'] as num?)?.toInt() ?? 0,
      );
}