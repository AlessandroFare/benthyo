import 'package:flutter/foundation.dart';

/// A curated marine-life group (Sharks, Corals & Anemones, ...). Every species
/// carries one, and a diver filters dive sites by the groups sighted there.
///
/// The list is fixed shipping data owned by the server (`critter_groups`), so
/// the app never invents a group; it renders what it is given, ordered by
/// `sortOrder`.
@immutable
class CritterGroup {
  const CritterGroup({
    required this.id,
    required this.slug,
    required this.name,
    this.nameIt,
    this.sortOrder = 0,
    this.siteCount = 0,
  });

  final String id;
  final String slug;
  final String name;
  final String? nameIt;
  final int sortOrder;

  /// Dive sites where a species of this group has been sighted, from
  /// `critter_group_site_counts`. Zero means nobody has logged one yet.
  final int siteCount;

  factory CritterGroup.fromJson(Map<String, dynamic> json) => CritterGroup(
        id: json['id'] as String,
        slug: json['slug'] as String,
        name: json['name'] as String,
        nameIt: json['name_it'] as String?,
        sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
        siteCount: (json['site_count'] as num?)?.toInt() ?? 0,
      );
}
