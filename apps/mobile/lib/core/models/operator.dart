import 'package:latlong2/latlong.dart';

import '../utils/geo_utils.dart';
import '../utils/json_utils.dart';
import 'enums.dart';

class Operator {
  const Operator({
    required this.id,
    required this.name,
    required this.slug,
    this.description,
    this.website,
    this.email,
    this.phone,
    this.address,
    this.location,
    this.countryCode,
    required this.operatorType,
    this.padiStoreId,
    this.ssiCenterId,
    required this.subscriptionTier,
    required this.subscriptionStatus,
    required this.metadata,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String slug;
  final String? description;
  final String? website;
  final String? email;
  final String? phone;
  final String? address;
  final LatLng? location;
  final String? countryCode;
  final OperatorType operatorType;
  final String? padiStoreId;
  final String? ssiCenterId;
  final SubscriptionTier subscriptionTier;
  final SubscriptionStatus subscriptionStatus;
  final Map<String, dynamic> metadata;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Public cover image (the centre's own site share image, harvested by the
  /// operator-logos ETL into metadata.cover_url). Null until one is known;
  /// the detail page then leads with the logo tile instead.
  String? get coverUrl {
    final v = metadata['cover_url'] as String?;
    return v == null || v.isEmpty ? null : v;
  }

  /// The centre's brand mark: the harvested logo when stored, else the
  /// favicon of its own website at 128px. Identification use only — the
  /// image stays on the centre's / Google's CDN, nothing is re-hosted here.
  String? get logoUrl {
    final direct = metadata['logo_url'] as String?;
    if (direct != null && direct.isNotEmpty) return direct;
    final host = _websiteHost;
    if (host == null) return null;
    return 'https://www.google.com/s2/favicons?domain=$host&sz=128';
  }

  String? get googlePlaceId {
    final v = metadata['google_place_id'] as String?;
    return v == null || v.isEmpty ? null : v;
  }

  String? get _websiteHost {
    final w = website?.trim();
    if (w == null || w.isEmpty) return null;
    final host = Uri.tryParse(w.startsWith('http') ? w : 'https://$w')?.host;
    return host == null || host.isEmpty ? null : host;
  }

  factory Operator.fromJson(Map<String, dynamic> json) => Operator(
        id: json['id'] as String,
        name: json['name'] as String,
        slug: json['slug'] as String,
        description: json['description'] as String?,
        website: json['website'] as String?,
        email: json['email'] as String?,
        phone: json['phone'] as String?,
        address: json['address'] as String?,
        location: parseGeography(json['location']),
        countryCode: json['country_code'] as String?,
        operatorType: OperatorTypeX.fromDb(json['operator_type'] as String),
        padiStoreId: json['padi_store_id'] as String?,
        ssiCenterId: json['ssi_center_id'] as String?,
        subscriptionTier:
            SubscriptionTierX.fromDb(json['subscription_tier'] as String),
        subscriptionStatus:
            SubscriptionStatusX.fromDb(json['subscription_status'] as String),
        metadata: parseMetadata(json['metadata']),
        createdAt: DateTime.parse(json['created_at'] as String),
        updatedAt: DateTime.parse(json['updated_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'slug': slug,
        'description': description,
        'website': website,
        'email': email,
        'phone': phone,
        'address': address,
        'location': location != null ? geographyToWkt(location!) : null,
        'country_code': countryCode,
        'operator_type': operatorType.dbValue,
        'padi_store_id': padiStoreId,
        'ssi_center_id': ssiCenterId,
        'subscription_tier': subscriptionTier.dbValue,
        'subscription_status': subscriptionStatus.dbValue,
        'metadata': metadata,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };
}
