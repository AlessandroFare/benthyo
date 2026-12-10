import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/models/critter_group.dart';
import '../../core/models/dive_site.dart';
import '../../core/models/dive_site_filters.dart';
import '../../core/models/enums.dart';
import '../../core/models/nearby_site.dart';
import '../../core/models/recent_diver.dart';
import '../../core/models/seasonal_forecast.dart';
import '../../core/models/site_climate.dart';
import '../../core/models/site_conditions.dart';
import '../../core/models/site_public_card.dart';
import '../../core/offline/site_catalog_cache.dart';
import '../../core/settings/saved_sites.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/utils/country_names.dart';
import 'site_hero.dart';

class DiveSitesRepository {
  DiveSitesRepository(this._client);

  final SupabaseClient _client;

  /// The site, from the network, then from the offline copy when that fails so
  /// a site the diver opened or saved still reads with no signal.
  Future<DiveSite?> fetchById(String id) async {
    try {
      final data =
          await _client.from('dive_sites').select().eq('id', id).maybeSingle();
      if (data == null) return null;
      unawaited(SiteCatalogCache.saveSites([data]));
      return DiveSite.fromJson(data);
    } catch (_) {
      final cached = await SiteCatalogCache.readSite(id);
      return cached == null ? null : DiveSite.fromJson(cached);
    }
  }

  /// The sites the diver saved, read by id so a saved site outside the first
  /// page of the catalogue still loads. Falls back to the offline copies.
  Future<List<DiveSite>> fetchByIds(List<String> ids) async {
    if (ids.isEmpty) return const [];
    try {
      final data =
          await _client.from('dive_sites').select().inFilter('id', ids);
      final rows = (data as List).cast<Map<String, dynamic>>();
      unawaited(SiteCatalogCache.saveSites(rows));
      return rows.map(DiveSite.fromJson).toList();
    } catch (_) {
      final rows = await SiteCatalogCache.readSites(ids);
      return rows.map(DiveSite.fromJson).toList();
    }
  }

  /// Every filtered point in one answer, clustered on the device from then on.
  /// The landing works the same way: one load, then zoom and pan are local.
  /// `dive_site_map_points_all` (migrations 119/145) keeps the payload to one
  /// [lat, lng, id, site_type, depth_max, name, region] array per point and
  /// carries the catalogue version, so the chart searches and refreshes on the
  /// device instead of downloading the answer again.
  Future<MapPointsAnswer> fetchAllMapPoints(DiveSiteFilters filters) async {
    // The map can ask twice while the shell settles; both callers get the same
    // answer instead of two of them.
    final inFlight = _allPointsInFlight;
    if (inFlight != null && _allPointsFilters == filters) return inFlight;
    _allPointsFilters = filters;
    final future = _fetchAllMapPoints(filters);
    _allPointsInFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_allPointsInFlight, future)) {
        _allPointsInFlight = null;
        _allPointsFilters = null;
      }
    }
  }

  Future<MapPointsAnswer>? _allPointsInFlight;
  DiveSiteFilters? _allPointsFilters;

  Future<MapPointsAnswer> _fetchAllMapPoints(DiveSiteFilters filters) async {
    try {
      final data = await _client.rpc<Map<String, dynamic>>(
        'dive_site_map_points_all',
        params: {
          'p_country': filters.countryCode,
          'p_region': filters.region,
          'p_difficulty': filters.difficulty?.name,
          'p_site_type': filters.siteType?.name,
          'p_access_type': filters.accessType?.name,
          'p_min_depth': filters.minDepth,
          'p_max_depth': filters.maxDepth,
          'p_verified_only': filters.verifiedOnly,
          'p_query': filters.query.trim(),
          'p_critter_group': filters.critterGroupId,
        },
      );
      unawaited(SiteCatalogCache.saveMapPoints(filters.mapCacheKey, data));
      return parseMapPointsAnswer(data, offline: false);
    } catch (_) {
      // No signal: the last chart answer opens instead of an empty map.
      final cached = await SiteCatalogCache.readMapPoints(filters.mapCacheKey);
      if (cached == null) rethrow;
      return parseMapPointsAnswer(cached, offline: true);
    }
  }

  /// The catalogue fingerprint the chart compares with its cached answer before
  /// downloading again. Null when the check itself fails: the caller then
  /// downloads, which is the safe direction.
  Future<String?> fetchCatalogVersion() async {
    try {
      final data = await _client.rpc<dynamic>('dive_site_catalog_version');
      return data?.toString();
    } catch (_) {
      return null;
    }
  }

  Future<List<DiveSite>> search(String query) async {
    final q = query.trim();
    // An empty query used to read 8,000 full rows (the old map/search sheet);
    // every caller now guards or searches only with a term.
    if (q.isEmpty) return const <DiveSite>[];
    final safe = q.replaceAll(RegExp(r'[,()]'), ' ');
    final data = await _client
        .from('dive_sites')
        .select()
        .or('name.ilike.%$safe%,region.ilike.%$safe%')
        .limit(50);
    final rows = (data as List).cast<Map<String, dynamic>>();
    return rows.map(DiveSite.fromJson).toList();
  }

  Future<SiteConditions> fetchConditions(String siteId) async {
    final data = await _client.rpc<Map<String, dynamic>>(
      'site_dive_conditions',
      params: {'p_site_id': siteId},
    );
    return SiteConditions.fromJson(data);
  }

  /// The hero the detail page shows once the catalogue photo is missing.
  ///
  /// Order: ETL site photo (already mirrored, licensed) → a photo from a
  /// sighting actually logged at this site → the top species seen here →
  /// a satellite view of the point, which always resolves. A dive-site hero
  /// that is `null` therefore never happens on the detail page; the drawn
  /// soundings in [ParallaxHeroPhoto] remain the last resort for a broken
  /// image URL.
  Future<SiteHero> fetchHero(DiveSite site) async {
    final metaHero = (site.metadata['hero_image'] as String?)?.trim();
    if (metaHero != null && metaHero.isNotEmpty) {
      final credit = (site.metadata['hero_image_credit'] as String?)?.trim();
      return SiteHero(
        url: metaHero,
        kind: SiteHeroKind.sitePhoto,
        caption: credit == null || credit.isEmpty ? null : 'Photo: $credit',
      );
    }
    try {
      final rows = await _client
          .from('sightings')
          .select('photo_urls')
          .eq('dive_site_id', site.id)
          .order('observed_at', ascending: false)
          .limit(10);
      for (final row in (rows as List).cast<Map<String, dynamic>>()) {
        final url = firstPhotoUrl(row['photo_urls']);
        if (url != null) {
          return SiteHero(
            url: url,
            kind: SiteHeroKind.sightingPhoto,
            caption: 'Photo from a sighting at this site',
          );
        }
      }
    } catch (_) {
      // No sighting access: fall through to the species layer.
    }
    try {
      final stats = await _client
          .from('species_dive_site_stats')
          .select('species_id')
          .eq('dive_site_id', site.id)
          .order('sighting_count', ascending: false)
          .limit(3);
      final ids = [
        for (final row in (stats as List).cast<Map<String, dynamic>>())
          if (row['species_id'] != null) row['species_id'] as String,
      ];
      if (ids.isNotEmpty) {
        final species = await _client
            .from('species')
            .select('id,image_url,common_name,scientific_name,metadata')
            .inFilter('id', ids);
        final byId = {
          for (final row in (species as List).cast<Map<String, dynamic>>())
            row['id'] as String: row,
        };
        for (final id in ids) {
          final row = byId[id];
          // Own photo first, then the same-genus lookalike the congener ETL
          // stored, then the same-family one — all real photographs,
          // honestly captioned below.
          final meta = (row?['metadata'] as Map?)?.cast<String, dynamic>() ??
              const <String, dynamic>{};
          final own = row?['image_url'] as String?;
          final congener = meta['congener_image_url'] as String?;
          final family = meta['family_image_url'] as String?;
          final url = own ?? congener ?? family;
          if (url == null || url.isEmpty) continue;
          final name = own != null
              ? ((row?['common_name'] as String?) ??
                  (row?['scientific_name'] as String?) ??
                  'marine life')
              : congener != null
                  ? 'a relative of it'
                  : 'a family relative';
          return SiteHero(
            url: url,
            kind: SiteHeroKind.speciesPhoto,
            caption:
                own != null ? 'Seen here: $name' : 'Seen here: photo of $name',
          );
        }
      }
    } catch (_) {
      // Stats not built for this site: the satellite layer below still works.
    }
    return SiteHero(
      url: satelliteHeroUrl(site.location),
      kind: SiteHeroKind.satellite,
      caption: 'Satellite view · Esri, Maxar, Earthstar Geographics',
    );
  }

  /// Monthly sea temperature from the climatology ETL. Null when the site has
  /// not been sampled yet, or when the table is missing on an older backend —
  /// the card just does not appear.
  Future<SiteClimate?> fetchClimate(String siteId) async {
    try {
      final data = await _client
          .from('site_climate')
          .select('month, mean_sst_c')
          .eq('dive_site_id', siteId)
          .order('month');
      final climate =
          SiteClimate.fromRows((data as List).cast<Map<String, dynamic>>());
      return climate.isEmpty ? null : climate;
    } catch (_) {
      return null;
    }
  }

  /// Community totals for a site. The RPC returns SQL NULL when the site does
  /// not exist, so a missing row is `null` rather than an empty card.
  Future<SitePublicCard?> fetchPublicCard(String siteId) async {
    final data = await _client.rpc<Map<String, dynamic>>(
      'site_public_card',
      params: {'p_site_id': siteId},
    );
    if (data.isEmpty) return null;
    return SitePublicCard.fromJson(data);
  }

  /// Sites within [radiusKm] of [point], nearest first. Includes the point
  /// itself when it is a dive site; the caller filters that out.
  Future<List<NearbySite>> fetchNearbySites(
    LatLng point, {
    double radiusKm = 100,
  }) async {
    final data = await _client.rpc<List<Map<String, dynamic>>>(
      'nearby_dive_sites',
      params: {
        'p_lat': point.latitude,
        'p_lng': point.longitude,
        'p_radius_km': radiusKm,
      },
    );
    return data.cast<Map<String, dynamic>>().map(NearbySite.fromJson).toList();
  }

  /// Site ids ranked by community sightings, summed over every species.
  /// Reads the aggregate table the species pages already use, so the ranking
  /// costs one request instead of one per site. The pair list is capped, so a
  /// site outside the cap can rank lower than it would on the full table.
  Future<Map<String, int>> fetchTopSightingSites({int limit = 6}) async {
    final data = await _client
        .from('species_dive_site_stats')
        .select('dive_site_id, sighting_count')
        .gt('sighting_count', 0)
        .order('sighting_count', ascending: false)
        .limit(1000);
    final totals = <String, int>{};
    for (final row in (data as List).cast<Map<String, dynamic>>()) {
      final id = row['dive_site_id'] as String?;
      if (id == null) continue;
      totals[id] =
          (totals[id] ?? 0) + ((row['sighting_count'] as num?)?.toInt() ?? 0);
    }
    final ranked = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return {for (final entry in ranked.take(limit)) entry.key: entry.value};
  }

  Future<List<SpeciesHeatmapRow>> fetchSpeciesHeatmap(String speciesId) async {
    final data = await _client.rpc<List<Map<String, dynamic>>>(
      'species_sighting_heatmap',
      params: {'p_species_id': speciesId},
    );
    return data
        .cast<Map<String, dynamic>>()
        .map(SpeciesHeatmapRow.fromJson)
        .toList();
  }

  Future<List<WreckPoint>> fetchWreckMapPoints() async {
    final data = await _client.rpc<Map<String, dynamic>>('wreck_map_points');
    final points = data['points'] as List<dynamic>? ?? const [];
    return points.map((raw) {
      final a = (raw as List<dynamic>).cast<dynamic>();
      return WreckPoint(
        lat: (a[0] as num).toDouble(),
        lng: (a[1] as num).toDouble(),
        id: a[2] as String,
        name: a[3] as String? ?? 'Wreck',
        depthMax: (a[4] as num?)?.toDouble(),
      );
    }).toList();
  }

  Future<List<NearbyWreck>> fetchNearbyWrecks(
    String siteId, {
    int radiusM = 5000,
  }) async {
    final data = await _client.rpc<dynamic>(
      'wreck_registry_nearby',
      params: {'p_site_id': siteId, 'p_radius_m': radiusM},
    );
    return (data as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(NearbyWreck.fromJson)
        .toList();
  }

  Future<List<RecentDiver>> fetchRecentDivers(String siteId) async {
    final data = await _client.rpc<List<Map<String, dynamic>>>(
      'recent_divers_at_site',
      params: {'p_site_id': siteId, 'p_days': 90},
    );
    return data.cast<Map<String, dynamic>>().map(RecentDiver.fromJson).toList();
  }

  /// Fetch dive sites with the [DiveSiteFilters] applied. The previous
  /// repository method only supported free-text search; this method
  /// supports country, region, difficulty, site type, access type,
  /// min/max depth, verified-only, and sort.
  Future<List<DiveSite>> fetchFiltered(DiveSiteFilters filters) async {
    // A marine-life group is a join, not a column, so it cannot ride the REST
    // builder below; it goes through `filtered_dive_sites` (migration 099),
    // which applies every other filter too. Intersecting in the client was
    // wrong: the base fetch is capped, so only the alphabetical head survived.
    if (filters.critterGroupId != null) {
      final data = await _client.rpc<List<Map<String, dynamic>>>(
        'filtered_dive_sites',
        params: {
          'p_country': filters.countryCode,
          'p_region': filters.region,
          'p_difficulty': filters.difficulty?.name,
          'p_site_type': filters.siteType?.name,
          'p_access_type': filters.accessType?.name,
          'p_min_depth': filters.minDepth,
          'p_max_depth': filters.maxDepth,
          'p_verified_only': filters.verifiedOnly,
          'p_query': filters.query.trim(),
          'p_critter_group': filters.critterGroupId,
          'p_sort': filters.sortBy.dbColumn,
        },
      );
      return data.map(DiveSite.fromJson).toList();
    }
    var query =
        _client.from('dive_sites').select().eq('site_status', 'dive_site');
    if (filters.countryCode != null) {
      query = query.eq('country_code', filters.countryCode!);
    }
    if (filters.region != null && filters.region!.isNotEmpty) {
      query = query.ilike('region', '%${filters.region}%');
    }
    if (filters.difficulty != null) {
      query = query.eq('difficulty', filters.difficulty!.name);
    }
    if (filters.siteType != null) {
      query = query.eq('site_type', filters.siteType!.name);
    }
    if (filters.accessType != null) {
      query = query.eq('access_type', filters.accessType!.name);
    }
    if (filters.minDepth != null) {
      query = query.gte('depth_max', filters.minDepth!);
    }
    if (filters.maxDepth != null) {
      query = query.lte('depth_min', filters.maxDepth!);
    }
    if (filters.verifiedOnly) {
      query = query.eq('verified', true);
    }
    if (filters.query.trim().isNotEmpty) {
      final q = filters.query.trim().replaceAll(RegExp(r'[,()]'), ' ');
      query = query.or('name.ilike.%$q%,region.ilike.%$q%');
    }
    final ascending = filters.sortBy == DiveSiteSort.name ||
        filters.sortBy == DiveSiteSort.country;
    final data = await query
        .order(filters.sortBy.dbColumn, ascending: ascending)
        .limit(5000);
    final rows = (data as List).cast<Map<String, dynamic>>();
    return rows.map(DiveSite.fromJson).toList();
  }

  /// Curated marine-life groups, each with the number of dive sites it has
  /// been sighted at. Two small reads: the group list and its aggregate view.
  Future<List<CritterGroup>> fetchCritterGroups() async {
    final groups = await _client
        .from('critter_groups')
        .select('id,slug,name,name_it,sort_order')
        .order('sort_order', ascending: true);
    final counts = await _client
        .from('critter_group_site_counts')
        .select('critter_group_id,site_count');
    final byId = <String, int>{
      for (final c in (counts as List).cast<Map<String, dynamic>>())
        c['critter_group_id'] as String: (c['site_count'] as num).toInt(),
    };
    return (groups as List).cast<Map<String, dynamic>>().map((g) {
      final id = g['id'] as String;
      return CritterGroup(
        id: id,
        slug: g['slug'] as String,
        name: g['name'] as String,
        nameIt: g['name_it'] as String?,
        sortOrder: (g['sort_order'] as num?)?.toInt() ?? 0,
        siteCount: byId[id] ?? 0,
      );
    }).toList();
  }

  /// Distinct country codes that have at least one dive site. Used to
  /// populate the country filter dropdown.
  Future<List<({String code, String name})>> fetchAvailableCountries() async {
    final data = await _client
        .from('dive_sites')
        .select('country_code, region')
        .eq('site_status', 'dive_site')
        .not('country_code', 'is', null)
        .limit(2000);
    final rows = (data as List).cast<Map<String, dynamic>>();
    final codes = <String>{
      for (final row in rows)
        if ((row['country_code'] as String?)?.isNotEmpty ?? false)
          row['country_code'] as String,
    };
    final sorted = codes.toList()..sort();
    return sorted.map((c) => (code: c, name: countryName(c))).toList();
  }

  Future<SeasonalForecast> fetchSeasonalForecast({
    required String speciesId,
    String? siteId,
  }) async {
    final data = await _client.rpc<Map<String, dynamic>>(
      'species_seasonal_forecast',
      params: {
        'p_species_id': speciesId,
        if (siteId != null) 'p_site_id': siteId,
      },
    );
    return SeasonalForecast.fromJson(data);
  }

  /// The centres that run this site, linked through `operator_dive_sites`
  /// (public read), so the site page can point a diver at someone to dive with.
  Future<List<SiteOperator>> fetchSiteOperators(String siteId) async {
    final data = await _client
        .from('operator_dive_sites')
        .select('operator:operators!operator_id(id, name, slug, operator_type)')
        .eq('dive_site_id', siteId);
    return (data as List)
        .cast<Map<String, dynamic>>()
        .map(SiteOperator.fromJson)
        .toList();
  }
}

/// One marker on the Explore chart: the fields a marker needs, not the whole
/// site row. The full [DiveSite] is fetched by id when one is tapped.
class DiveSiteMapPoint {
  const DiveSiteMapPoint({
    required this.location,
    required this.siteType,
    this.id,
    this.name,
    this.depthMax,
    this.region,
  });

  final String? id;
  final String? name;
  final LatLng location;
  final SiteType siteType;
  final int? depthMax;
  final String? region;

  /// `dive_site_map_points_all` rows are arrays to keep 50k of them small:
  /// `[lat, lng, id, site_type, depth_max, name, region]`. Name arrived in
  /// migration 119 and region in 145, so an older cached answer simply has
  /// neither; its missing version makes the chart refresh it.
  factory DiveSiteMapPoint.fromArray(List<dynamic> row) {
    return DiveSiteMapPoint(
      location: LatLng(
        (row[0] as num).toDouble(),
        (row[1] as num).toDouble(),
      ),
      id: row[2] as String?,
      siteType: SiteTypeX.fromDb(row[3] as String? ?? 'other'),
      depthMax: (row[4] as num?)?.toInt(),
      name: row.length > 5 ? row[5] as String? : null,
      region: row.length > 6 ? row[6] as String? : null,
    );
  }
}

/// The chart's answer, from the network or from the cache.
typedef MapPointsAnswer = ({
  int total,
  List<DiveSiteMapPoint> points,
  bool offline,
  String? version,
});

/// Parses a `dive_site_map_points_all` answer. A cached answer written before
/// migration 145 has no version and no region; it still parses.
MapPointsAnswer parseMapPointsAnswer(
  Map<String, dynamic> data, {
  required bool offline,
}) {
  final points = (data['points'] as List? ?? const [])
      .cast<List<dynamic>>()
      .map(DiveSiteMapPoint.fromArray)
      .toList();
  return (
    total: (data['total'] as num?)?.toInt() ?? points.length,
    points: points,
    offline: offline,
    version: data['version'] as String?,
  );
}

class SpeciesHeatmapRow {
  const SpeciesHeatmapRow({
    required this.siteId,
    required this.name,
    required this.lat,
    required this.lng,
    required this.sightingCount,
  });

  final String siteId;
  final String name;
  final double lat;
  final double lng;
  final int sightingCount;

  factory SpeciesHeatmapRow.fromJson(Map<String, dynamic> json) {
    return SpeciesHeatmapRow(
      siteId: json['dive_site_id'] as String,
      name: json['name'] as String,
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      sightingCount: (json['sighting_count'] as num).toInt(),
    );
  }
}

final diveSitesRepositoryProvider = Provider<DiveSitesRepository>((ref) {
  return DiveSitesRepository(ref.watch(supabaseClientProvider));
});

/// The current map filter state. Persisted to SharedPreferences by the
/// map screen on change; consumed by [diveSitesFilteredProvider] and the
/// filter sheet.
final diveSiteFiltersProvider =
    StateProvider<DiveSiteFilters>((ref) => DiveSiteFilters.empty);

/// Distinct list of country codes present in the dive_sites table.
final availableCountriesProvider =
    FutureProvider<List<({String code, String name})>>((ref) {
  return ref.watch(diveSitesRepositoryProvider).fetchAvailableCountries();
});

/// The diver's saved sites, resolved by id from the saved-ids list.
final savedDiveSitesProvider = FutureProvider<List<DiveSite>>((ref) {
  final ids = ref.watch(savedSitesProvider).toList();
  return ref.watch(diveSitesRepositoryProvider).fetchByIds(ids);
});

/// Full site rows for a set of ids, keyed by a sorted comma-joined list so the
/// Explore sheet makes one request per visible set, not one per card.
final diveSitesByIdsProvider =
    FutureProvider.family<List<DiveSite>, String>((ref, ids) {
  if (ids.isEmpty) return Future.value(const <DiveSite>[]);
  return ref.watch(diveSitesRepositoryProvider).fetchByIds(ids.split(','));
});

/// Curated marine-life groups with their site counts. Backs the "Marine life"
/// section of the filter sheet.
final critterGroupsProvider = FutureProvider<List<CritterGroup>>((ref) {
  return ref.watch(diveSitesRepositoryProvider).fetchCritterGroups();
});

/// Filtered + sorted list of dive sites. The map screen, the list
/// screen, and the dashboard's "operators/me/sites" view all consume
/// this single source of truth.
final diveSitesFilteredProvider = FutureProvider<List<DiveSite>>((ref) async {
  final filters = ref.watch(diveSiteFiltersProvider);
  return ref.watch(diveSitesRepositoryProvider).fetchFiltered(filters);
});

final diveSiteProvider = FutureProvider.family<DiveSite?, String>((ref, id) {
  return ref.watch(diveSitesRepositoryProvider).fetchById(id);
});

/// The resolved hero for the detail page (see DiveSitesRepository.fetchHero).
/// Keyed by site id; the site row itself comes from [diveSiteProvider]'s
/// cache, so the detail page pays no extra request for the common case.
final siteHeroProvider =
    FutureProvider.family<SiteHero, String>((ref, id) async {
  final site = await ref.watch(diveSiteProvider(id).future);
  if (site == null) {
    throw StateError('No dive site $id for hero resolution');
  }
  return ref.watch(diveSitesRepositoryProvider).fetchHero(site);
});

final diveSiteSearchProvider =
    FutureProvider.family<List<DiveSite>, String>((ref, query) {
  return ref.watch(diveSitesRepositoryProvider).search(query);
});

final siteConditionsProvider =
    FutureProvider.family<SiteConditions, String>((ref, siteId) {
  return ref.watch(diveSitesRepositoryProvider).fetchConditions(siteId);
});

final sitePublicCardProvider =
    FutureProvider.family<SitePublicCard?, String>((ref, siteId) {
  return ref.watch(diveSitesRepositoryProvider).fetchPublicCard(siteId);
});

final nearbySitesProvider =
    FutureProvider.family<List<NearbySite>, LatLng>((ref, point) {
  return ref.watch(diveSitesRepositoryProvider).fetchNearbySites(point);
});

/// A site with the community sightings recorded against it.
class TopSite {
  const TopSite({required this.site, required this.sightings});

  final DiveSite site;
  final int sightings;
}

/// The most-sighted sites, for the directory's "Best dive sites" section.
final topSitesProvider = FutureProvider<List<TopSite>>((ref) async {
  final repository = ref.watch(diveSitesRepositoryProvider);
  final totals = await repository.fetchTopSightingSites();
  final sites = await repository.fetchByIds(totals.keys.toList());
  final byId = {for (final site in sites) site.id: site};
  return [
    for (final entry in totals.entries)
      if (byId[entry.key] != null)
        TopSite(site: byId[entry.key]!, sightings: entry.value),
  ];
});

final nearbyWrecksProvider =
    FutureProvider.family<List<NearbyWreck>, String>((ref, siteId) {
  return ref.watch(diveSitesRepositoryProvider).fetchNearbyWrecks(siteId);
});

final wreckMapPointsProvider = FutureProvider<List<WreckPoint>>((ref) {
  return ref.watch(diveSitesRepositoryProvider).fetchWreckMapPoints();
});

/// A point of the off-by-default wreck layer. Not a dive site.
class WreckPoint {
  const WreckPoint({
    required this.lat,
    required this.lng,
    required this.id,
    required this.name,
    this.depthMax,
  });

  final double lat;
  final double lng;
  final String id;
  final String name;
  final double? depthMax;
}

/// A wreck from the chart registry (Wikidata shipwrecks, EMODnet charted
/// wrecks) close to a dive site. Unverified: context, not a dive site.
class NearbyWreck {
  const NearbyWreck({
    required this.id,
    required this.name,
    required this.distanceM,
    this.depthMax,
    this.countryCode,
    this.source,
    this.wikidataId,
  });

  final String id;
  final String name;
  final int distanceM;
  final double? depthMax;
  final String? countryCode;
  final String? source;
  final String? wikidataId;

  factory NearbyWreck.fromJson(Map<String, dynamic> json) => NearbyWreck(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'Wreck',
        distanceM: (json['distance_m'] as num?)?.toInt() ?? 0,
        depthMax: (json['depth_max'] as num?)?.toDouble(),
        countryCode: json['country_code'] as String?,
        source: json['source'] as String?,
        wikidataId: json['wikidata_id'] as String?,
      );
}

/// A dive centre that runs a given site.
class SiteOperator {
  const SiteOperator({
    required this.id,
    required this.name,
    required this.slug,
    required this.type,
  });

  final String id;
  final String name;
  final String slug;
  final String type;

  factory SiteOperator.fromJson(Map<String, dynamic> json) {
    final op = json['operator'] as Map<String, dynamic>? ?? json;
    return SiteOperator(
      id: op['id'] as String,
      name: op['name'] as String,
      slug: op['slug'] as String,
      type: (op['operator_type'] as String? ?? '').replaceAll('_', ' '),
    );
  }
}

final siteOperatorsProvider =
    FutureProvider.family<List<SiteOperator>, String>((ref, siteId) {
  return ref.watch(diveSitesRepositoryProvider).fetchSiteOperators(siteId);
});

/// Seasonal sea temperature for a site, from the public climatology ETL.
final siteClimateProvider =
    FutureProvider.family<SiteClimate?, String>((ref, siteId) {
  return ref.watch(diveSitesRepositoryProvider).fetchClimate(siteId);
});

/// The briefing a diver reads before getting in: entry, exit, mooring and the
/// hazards, plus the marker coordinates the centre placed on the chart.
class SiteBriefingData {
  const SiteBriefingData({
    this.entryNotes,
    this.exitNotes,
    this.mooringNotes,
    this.hazards,
    this.entryLat,
    this.entryLng,
    this.exitLat,
    this.exitLng,
    this.mooringLat,
    this.mooringLng,
  });

  final String? entryNotes;
  final String? exitNotes;
  final String? mooringNotes;
  final String? hazards;
  final double? entryLat;
  final double? entryLng;
  final double? exitLat;
  final double? exitLng;
  final double? mooringLat;
  final double? mooringLng;

  bool get hasText =>
      (entryNotes?.isNotEmpty ?? false) ||
      (exitNotes?.isNotEmpty ?? false) ||
      (mooringNotes?.isNotEmpty ?? false) ||
      (hazards?.isNotEmpty ?? false);

  bool get isEmpty =>
      !hasText && entryLat == null && exitLat == null && mooringLat == null;

  Map<String, dynamic> toJson() => {
        'entry_notes': entryNotes,
        'exit_notes': exitNotes,
        'mooring_notes': mooringNotes,
        'hazards': hazards,
        'entry_lat': entryLat,
        'entry_lng': entryLng,
        'exit_lat': exitLat,
        'exit_lng': exitLng,
        'mooring_lat': mooringLat,
        'mooring_lng': mooringLng,
      };

  factory SiteBriefingData.fromJson(Map<String, dynamic> json) {
    double? d(Object? value) => (value as num?)?.toDouble();
    return SiteBriefingData(
      entryNotes: json['entry_notes'] as String?,
      exitNotes: json['exit_notes'] as String?,
      mooringNotes: json['mooring_notes'] as String?,
      hazards: json['hazards'] as String?,
      entryLat: d(json['entry_lat']),
      entryLng: d(json['entry_lng']),
      exitLat: d(json['exit_lat']),
      exitLng: d(json['exit_lng']),
      mooringLat: d(json['mooring_lat']),
      mooringLng: d(json['mooring_lng']),
    );
  }
}

final siteBriefingProvider =
    FutureProvider.family<SiteBriefingData?, String>((ref, siteId) async {
  final client = ref.watch(supabaseClientProvider);

  try {
    final site = await client
        .from('dive_sites')
        .select(
          'entry_lat, entry_lng, exit_lat, exit_lng, mooring_lat, mooring_lng',
        )
        .eq('id', siteId)
        .maybeSingle();
    if (site == null) return null;

    final rows = await client
        .from('dive_site_briefings')
        .select('language, entry_notes, exit_notes, mooring_notes, hazards')
        .eq('dive_site_id', siteId);

    final list = (rows as List).cast<Map<String, dynamic>>();
    // The diver's own language first, then English, then whatever the centre
    // wrote. Only English exists today, but an added language takes effect
    // without touching this code.
    final lang = PlatformDispatcher.instance.locale.languageCode;
    final chosen = list.where((r) => r['language'] == lang).firstOrNull ??
        list.where((r) => r['language'] == 'en').firstOrNull ??
        list.firstOrNull;

    double? d(Object? value) => (value as num?)?.toDouble();

    final data = SiteBriefingData(
      entryNotes: chosen?['entry_notes'] as String?,
      exitNotes: chosen?['exit_notes'] as String?,
      mooringNotes: chosen?['mooring_notes'] as String?,
      hazards: chosen?['hazards'] as String?,
      entryLat: d(site['entry_lat']),
      entryLng: d(site['entry_lng']),
      exitLat: d(site['exit_lat']),
      exitLng: d(site['exit_lng']),
      mooringLat: d(site['mooring_lat']),
      mooringLng: d(site['mooring_lng']),
    );
    unawaited(SiteCatalogCache.saveBriefing(siteId, data.toJson()));
    return data;
  } catch (_) {
    // The briefing is read at the site, often the place with the worst signal:
    // fall back to the copy saved the last time it loaded.
    final cached = await SiteCatalogCache.readBriefing(siteId);
    return cached == null ? null : SiteBriefingData.fromJson(cached);
  }
});
