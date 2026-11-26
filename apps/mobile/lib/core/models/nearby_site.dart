/// A site returned by the `nearby_dive_sites` RPC, with distance from the
/// site the diver is looking at.
class NearbySite {
  const NearbySite({
    required this.id,
    required this.name,
    required this.distanceM,
    this.slug = '',
    this.countryCode = '',
    this.region,
  });

  final String id;
  final String name;
  final String slug;
  final String countryCode;
  final String? region;
  final double distanceM;

  factory NearbySite.fromJson(Map<String, dynamic> json) => NearbySite(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'Dive site',
        slug: json['slug'] as String? ?? '',
        countryCode: json['country_code'] as String? ?? '',
        region: json['region'] as String?,
        distanceM: (json['distance_m'] as num?)?.toDouble() ?? 0,
      );
}