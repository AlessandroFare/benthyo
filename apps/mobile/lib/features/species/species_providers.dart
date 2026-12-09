import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/models/species.dart';
import '../../core/supabase/supabase_client.dart';

/// Scores species matches for identification search.
int scoreSpeciesMatch(Species species, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return 0;

  var score = 0;
  if (species.scientificName.toLowerCase() == q) score += 100;
  if (species.scientificName.toLowerCase().startsWith(q)) score += 50;
  if (species.scientificName.toLowerCase().contains(q)) score += 20;

  for (final name in [
    species.commonName,
    species.commonNameIt,
    species.commonNameEs,
  ]) {
    if (name == null) continue;
    final lower = name.toLowerCase();
    if (lower == q) {
      score += 80;
    } else if (lower.startsWith(q)) {
      score += 40;
    } else if (lower.contains(q)) {
      score += 15;
    }
  }

  if (species.family?.toLowerCase().contains(q) ?? false) score += 10;
  if (species.genus?.toLowerCase().startsWith(q) ?? false) score += 25;

  return score;
}

List<Species> rankSpeciesMatches(List<Species> species, String query) {
  final scored = species
      .map((s) => MapEntry(s, scoreSpeciesMatch(s, query)))
      .where((e) => e.value > 0)
      .toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return scored.map((e) => e.key).toList();
}

class SpeciesRepository {
  SpeciesRepository(this._client);

  final SupabaseClient _client;

  Future<List<Species>> fetchAll({int limit = 100, int offset = 0}) async {
    final data = await _client
        .from('species')
        .select('*, critter_groups(name)')
        // AI-created rows stay out of the catalogue until enriched (migration 140).
        .eq('is_published', true)
        // postgrest's order() defaults to descending; the catalogue is A→Z.
        .order('scientific_name', ascending: true)
        // id breaks ties so a page boundary can never repeat or skip a row.
        .order('id', ascending: true)
        .range(offset, offset + limit - 1);
    final rows = (data as List).cast<Map<String, dynamic>>();
    return rows.map(Species.fromJson).toList();
  }

  Future<Species?> fetchById(String id) async {
    final data = await _client
        .from('species')
        .select('*, critter_groups(name)')
        .eq('id', id)
        .maybeSingle();
    if (data == null) return null;
    return Species.fromJson(data);
  }

  Future<List<Species>> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return fetchAll();
    // PostgREST or() splits on commas and parens; strip them from user input.
    final safe = q.replaceAll(RegExp(r'[,()]'), ' ');
    final data = await _client
        .from('species')
        .select('*, critter_groups(name)')
        .eq('is_published', true)
        .or(
          'scientific_name.ilike.%$safe%,common_name.ilike.%$safe%,common_name_it.ilike.%$safe%,family.ilike.%$safe%',
        )
        .limit(50);
    final rows = (data as List).cast<Map<String, dynamic>>();
    final results = rows.map(Species.fromJson).toList();
    return rankSpeciesMatches(results, q);
  }
}

final speciesRepositoryProvider = Provider<SpeciesRepository>((ref) {
  return SpeciesRepository(ref.watch(supabaseClientProvider));
});

/// Rows per page of the A→Z catalogue. Both the browser and the picker load a
/// page at a time as the diver scrolls; before this they stopped at the first
/// 100 species with no way to reach the rest.
const speciesPageSize = 50;

/// The A→Z catalogue, one page at a time. Pages are appended instead of
/// re-fetched: growing the list from 50 to 100 rows used to download the first
/// 100 again, so scrolling to the end was quadratic.
class SpeciesCatalogue extends AsyncNotifier<List<Species>> {
  int _pages = 0;
  bool _loadingMore = false;
  bool _disposed = false;

  /// Pages requested so far, for `shouldLoadNextPage`.
  int get pages => _pages;

  @override
  Future<List<Species>> build() async {
    _pages = 0;
    _loadingMore = false;
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    return _nextPage();
  }

  Future<List<Species>> _nextPage() async {
    final rows = await ref.read(speciesRepositoryProvider).fetchAll(
          limit: speciesPageSize,
          offset: _pages * speciesPageSize,
        );
    _pages++;
    return rows;
  }

  /// Appends the next page. A failure keeps the rows already on screen; the
  /// next scroll asks again.
  Future<void> loadMore() async {
    if (_loadingMore) return;
    final current = state.valueOrNull;
    if (current == null) return;
    // A short page was the last one.
    if (current.length < _pages * speciesPageSize) return;
    _loadingMore = true;
    try {
      final next = await _nextPage();
      if (_disposed) return;
      state = AsyncData([...current, ...next]);
    } catch (_) {
      // Keep the list; the next scroll retries.
    } finally {
      _loadingMore = false;
    }
  }
}

final speciesListProvider =
    AsyncNotifierProvider<SpeciesCatalogue, List<Species>>(
  SpeciesCatalogue.new,
);

final speciesProvider = FutureProvider.family<Species?, String>((ref, id) {
  return ref.watch(speciesRepositoryProvider).fetchById(id);
});

/// Published species, for the collection denominator in Sea life. A count
/// response carries the total in its header, so only one row is downloaded.
final speciesCatalogueCountProvider = FutureProvider<int>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final response = await client
      .from('species')
      .select('id')
      .eq('is_published', true)
      .limit(1)
      .count(CountOption.exact);
  return response.count;
});

final speciesSearchProvider =
    FutureProvider.family<List<Species>, String>((ref, query) {
  return ref.watch(speciesRepositoryProvider).search(query);
});
