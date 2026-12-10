import '../utils/json_utils.dart';
import 'enums.dart';

class Species {
  const Species({
    required this.id,
    required this.scientificName,
    this.commonName,
    this.commonNameIt,
    this.commonNameEs,
    this.family,
    this.genus,
    this.orderName,
    this.className,
    this.phylum,
    this.kingdom,
    this.inatTaxonId,
    this.wormsId,
    this.gbifTaxonKey,
    this.description,
    this.maxDepthM,
    this.minDepthM,
    this.typicalLengthCm,
    this.conservationStatus,
    this.imageUrl,
    this.imageLicense,
    this.imageAttribution,
    this.imageSource,
    required this.metadata,
    this.critterGroupName,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String scientificName;
  final String? commonName;
  final String? commonNameIt;
  final String? commonNameEs;
  final String? family;
  final String? genus;
  final String? orderName;
  final String? className;
  final String? phylum;
  final String? kingdom;
  final int? inatTaxonId;
  final int? wormsId;
  final int? gbifTaxonKey;
  final String? description;
  final double? maxDepthM;
  final double? minDepthM;
  final double? typicalLengthCm;
  final ConservationStatus? conservationStatus;
  final String? imageUrl;

  /// CC credit for [imageUrl]: most catalogue photos are CC BY / CC BY-SA and
  /// the licence requires naming the author, so it is shown under the image.
  final String? imageLicense;
  final String? imageAttribution;

  /// Where [imageUrl] came from. `wikimedia_illustration` means a drawing
  /// stands in for a missing photograph, so the credit must not call it a photo.
  final String? imageSource;
  final Map<String, dynamic> metadata;

  /// Curated marine-life group name (e.g. "Sharks"), read from the embedded
  /// `critter_groups` row. Null on rows fetched without the embed.
  final String? critterGroupName;
  final DateTime createdAt;
  final DateTime updatedAt;

  String displayName({String locale = 'en'}) {
    if (locale.startsWith('it') && commonNameIt != null) {
      return commonNameIt!;
    }
    if (locale.startsWith('es') && commonNameEs != null) {
      return commonNameEs!;
    }
    return commonName ?? scientificName;
  }

  /// Photograph of a congener (same genus), filled by the species-congener
  /// ETL for species with no photo of their own. Shown only as a lookalike
  /// and always captioned as such — never presented as this species.
  String? get congenerImageUrl {
    final v = metadata['congener_image_url'] as String?;
    return v == null || v.isEmpty ? null : v;
  }

  String? get congenerName {
    final v = metadata['congener_name'] as String?;
    return v == null || v.isEmpty ? null : v;
  }

  bool get isCongenerPhoto => imageUrl == null && congenerImageUrl != null;

  /// Photograph of a relative in the same family, for species uncovered by
  /// both their own photo and the congener layer. Same honesty contract.
  String? get familyImageUrl {
    final v = metadata['family_image_url'] as String?;
    return v == null || v.isEmpty ? null : v;
  }

  String? get familyPhotoName {
    final v = metadata['family_name'] as String?;
    return v == null || v.isEmpty ? null : v;
  }

  bool get isFamilyPhoto =>
      imageUrl == null && congenerImageUrl == null && familyImageUrl != null;

  /// Own photo first, congener lookalike second, family lookalike third,
  /// generated thumb last.
  String? get displayImageUrl => imageUrl ?? congenerImageUrl ?? familyImageUrl;

  /// Two-letter watermark for the generated thumb ("Gx" for a binomial):
  /// genus initial + epithet initial, from the scientific name.
  String get binomialInitials {
    final parts = scientificName.trim().split(RegExp(r'\s+'));
    final first = parts.isEmpty ? '?' : parts.first[0].toUpperCase();
    final epithet = parts.skip(1).where((p) => !p.startsWith('('));
    final second = epithet.isEmpty ? '' : epithet.first[0].toUpperCase();
    return '$first$second';
  }

  factory Species.fromJson(Map<String, dynamic> json) => Species(
        id: json['id'] as String,
        scientificName: json['scientific_name'] as String,
        commonName: json['common_name'] as String?,
        commonNameIt: json['common_name_it'] as String?,
        commonNameEs: json['common_name_es'] as String?,
        family: json['family'] as String?,
        genus: json['genus'] as String?,
        orderName: json['order_name'] as String?,
        className: json['class_name'] as String?,
        phylum: json['phylum'] as String?,
        kingdom: json['kingdom'] as String?,
        inatTaxonId: parseInt(json['inat_taxon_id']),
        wormsId: parseInt(json['worms_id']),
        gbifTaxonKey: parseInt(json['gbif_taxon_key']),
        description: json['description'] as String?,
        maxDepthM: parseDouble(json['max_depth_m']),
        minDepthM: parseDouble(json['min_depth_m']),
        typicalLengthCm: parseDouble(json['typical_length_cm']),
        conservationStatus:
            ConservationStatusX.fromDb(json['conservation_status'] as String?),
        imageUrl: json['image_url'] as String?,
        imageLicense: json['image_license'] as String?,
        imageAttribution: json['image_attribution'] as String?,
        imageSource: json['image_source'] as String?,
        metadata: parseMetadata(json['metadata']),
        critterGroupName: (json['critter_groups']
            as Map<String, dynamic>?)?['name'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
        updatedAt: DateTime.parse(json['updated_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'scientific_name': scientificName,
        'common_name': commonName,
        'common_name_it': commonNameIt,
        'common_name_es': commonNameEs,
        'family': family,
        'genus': genus,
        'order_name': orderName,
        'class_name': className,
        'phylum': phylum,
        'kingdom': kingdom,
        'inat_taxon_id': inatTaxonId,
        'worms_id': wormsId,
        'gbif_taxon_key': gbifTaxonKey,
        'description': description,
        'max_depth_m': maxDepthM,
        'min_depth_m': minDepthM,
        'typical_length_cm': typicalLengthCm,
        'conservation_status': conservationStatus?.dbValue,
        'image_url': imageUrl,
        'metadata': metadata,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };
}
