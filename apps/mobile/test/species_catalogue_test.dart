import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:benthyo/core/models/species.dart';
import 'package:benthyo/features/species/species_providers.dart';

/// Serves full pages of 50 until [lastPageSize], recording the offsets asked
/// for. The real repository is never touched.
class _FakeSpeciesRepository extends SpeciesRepository {
  _FakeSpeciesRepository()
      : super(SupabaseClient('https://example.supabase.co', 'test-key'));

  final offsets = <int>[];
  int lastPageSize = 7;

  @override
  Future<List<Species>> fetchAll({int limit = 100, int offset = 0}) async {
    offsets.add(offset);
    final size = offset >= speciesPageSize * 2 ? lastPageSize : limit;
    return List.generate(
      size,
      (i) => Species(
        id: '${offset + i}',
        scientificName: 'Species ${offset + i}',
        metadata: const {},
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );
  }
}

void main() {
  test('species pages append instead of refetching from zero', () async {
    final repository = _FakeSpeciesRepository();
    final container = ProviderContainer(
      overrides: [speciesRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final first = await container.read(speciesListProvider.future);
    expect(first.length, speciesPageSize);

    final catalogue = container.read(speciesListProvider.notifier);
    await catalogue.loadMore();
    expect(
      container.read(speciesListProvider).value?.length,
      speciesPageSize * 2,
    );

    // A short page ends the catalogue; the next scroll must not ask again.
    await catalogue.loadMore();
    await catalogue.loadMore();
    expect(repository.offsets, [0, speciesPageSize, speciesPageSize * 2]);
    expect(
      container.read(speciesListProvider).value?.length,
      speciesPageSize * 2 + repository.lastPageSize,
    );
  });
}
