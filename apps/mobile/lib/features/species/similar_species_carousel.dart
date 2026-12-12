import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/edge_fade.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/species_thumb.dart';
import '../../core/widgets/ui_kit.dart';

/// Species ID + name + similarity score. The shape returned by
/// `find_similar_species` in migration 032.
class SimilarSpecies {
  SimilarSpecies({
    required this.id,
    required this.scientificName,
    required this.commonName,
    required this.similarity,
    this.imageUrl,
  });

  final String id;
  final String scientificName;
  final String? commonName;
  final double similarity;

  /// Own photo, else the congener/family lookalike stored in metadata,
  /// else null (the card then draws the generated thumb).
  final String? imageUrl;

  factory SimilarSpecies.fromJson(Map<String, dynamic> json) => SimilarSpecies(
        id: json['id'] as String,
        scientificName: json['scientific_name'] as String,
        commonName: json['common_name'] as String?,
        similarity: (json['similarity'] as num).toDouble(),
        imageUrl: _displayImage(json),
      );

  static String? _displayImage(Map<String, dynamic> json) {
    final own = json['image_url'] as String?;
    if (own != null && own.isNotEmpty) return own;
    final meta = (json['metadata'] as Map?)?.cast<String, dynamic>();
    final congener = meta?['congener_image_url'] as String?;
    if (congener != null && congener.isNotEmpty) return congener;
    final family = meta?['family_image_url'] as String?;
    return family == null || family.isEmpty ? null : family;
  }
}

/// Resolves related species for the given species id. Uses the
/// `find_similar_species` RPC (migration 032) with the species' own
/// embedding, then falls back to same-genus/same-family species when the
/// species has no embedding.
final similarSpeciesProvider =
    FutureProvider.family<List<SimilarSpecies>, String>((ref, speciesId) async {
  final client = ref.watch(supabaseClientProvider);

  Map<String, dynamic>? current;
  try {
    current = await client
        .from('species')
        .select('family, genus, embedding')
        .eq('id', speciesId)
        .maybeSingle();
  } catch (_) {
    return const <SimilarSpecies>[];
  }
  if (current == null) return const <SimilarSpecies>[];

  final embedding = _parseEmbedding(current['embedding']);
  if (embedding != null) {
    try {
      final res = await client.rpc<List<Map<String, dynamic>>>(
        'find_similar_species',
        params: {
          'p_embedding': embedding,
          'p_limit': 5,
          'p_min_sim': 0.65,
        },
      );
      if (res.isNotEmpty) {
        return res.map(SimilarSpecies.fromJson).toList();
      }
    } catch (_) {
      // ignore — fall through to taxonomy fallback.
    }
  }

  final family = current['family'] as String?;
  final genus = current['genus'] as String?;
  if (family == null && genus == null) return const <SimilarSpecies>[];

  try {
    var query = client
        .from('species')
        .select('id, scientific_name, common_name, image_url, metadata')
        .neq('id', speciesId);
    query =
        genus != null ? query.eq('genus', genus) : query.eq('family', family!);
    final res = await query.order('scientific_name').limit(5);
    final rows = (res as List).cast<Map<String, dynamic>>();
    return rows
        .map(
          (r) => SimilarSpecies(
            id: r['id'] as String,
            scientificName: r['scientific_name'] as String,
            commonName: r['common_name'] as String?,
            similarity: 0.0,
            imageUrl: SimilarSpecies._displayImage(r),
          ),
        )
        .toList();
  } catch (_) {
    return const <SimilarSpecies>[];
  }
});

/// pgvector comes back from PostgREST as `"[0.1,0.2,...]"` (or as a list
/// when the column is cast); normalise it to the list the RPC expects.
List<double>? _parseEmbedding(dynamic raw) {
  if (raw is List) {
    final values = raw.map((e) => (e as num).toDouble()).toList();
    return values.isEmpty ? null : values;
  }
  if (raw is String) {
    final body = raw.trim().replaceAll(RegExp(r'^\[|\]$'), '');
    if (body.isEmpty) return null;
    final values =
        body.split(',').map((s) => double.tryParse(s.trim())).toList();
    if (values.any((v) => v == null)) return null;
    return values.cast<double>();
  }
  return null;
}

/// Horizontal carousel of "You may also see" species. Shown at the
/// bottom of the species detail screen.
class SimilarSpeciesCarousel extends ConsumerWidget {
  const SimilarSpeciesCarousel({super.key, required this.speciesId});

  final String speciesId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final similar = ref.watch(similarSpeciesProvider(speciesId));
    return AsyncValueWidget(
      value: similar,
      loading: const _SimilarSpeciesSkeleton(),
      onRetry: () => ref.invalidate(similarSpeciesProvider(speciesId)),
      data: (items) {
        if (items.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.travel_explore, size: 18),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      'You may also see',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 156,
                child: EdgeFade(
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    itemCount: items.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final item = items[i];
                      return _SimilarSpeciesCard(item: item);
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Typed placeholder for the carousel while similar species load: header
/// line plus three cards at the real 140x156 size. Paint only.
class _SimilarSpeciesSkeleton extends StatelessWidget {
  const _SimilarSpeciesSkeleton();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AppSkeleton(
        enabled: true,
        child: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: SkeletonBox(width: 150, height: 20),
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 156,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  itemCount: 3,
                  separatorBuilder: (_, __) =>
                      const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (_, __) => const _SimilarSkeletonCard(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SimilarSkeletonCard extends StatelessWidget {
  const _SimilarSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: cardOn(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(width: 124, height: 64, radius: AppRadius.sm),
          SizedBox(height: 6),
          SkeletonBox(width: 100, height: 14),
          SizedBox(height: 4),
          SkeletonBox(width: 80, height: 11),
        ],
      ),
    );
  }
}

class _SimilarSpeciesCard extends StatelessWidget {
  const _SimilarSpeciesCard({required this.item});
  final SimilarSpecies item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final title = item.commonName ?? item.scientificName;
    final semanticsLabel = title == item.scientificName
        ? title
        : '$title, ${item.scientificName}';
    void onTap() => context.push('/species/${item.id}');
    return Semantics(
      button: true,
      label: semanticsLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
      color: cardOn(context),
      elevation: 1.5,
      shadowColor: AppColors.ink.withValues(alpha: 0.10),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/species/${item.id}'),
        child: SizedBox(
          width: 140,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 124,
                  height: 64,
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: scheme.outline),
                  ),
                  child: item.imageUrl != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: CachedNetworkImage(
                            imageUrl: item.imageUrl!,
                            width: 124,
                            height: 64,
                            fit: BoxFit.cover,
                            fadeInDuration:
                                MediaQuery.maybeDisableAnimationsOf(context) ??
                                        false
                                    ? Duration.zero
                                    : const Duration(milliseconds: 200),
                            fadeInCurve: Curves.easeOut,
                            errorWidget: (_, __, ___) => SpeciesThumb(
                              width: 124,
                              height: 64,
                              radius: AppRadius.sm,
                              color: scheme.surface,
                              variant: item.scientificName.length,
                            ),
                          ),
                        )
                      : SpeciesThumb(
                          width: 124,
                          height: 64,
                          radius: AppRadius.sm,
                          color: scheme.surface,
                          variant: item.scientificName.length,
                        ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.commonName ?? item.scientificName,
                  style: textTheme.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  item.scientificName,
                  style: textTheme.labelSmall?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
      ),
      ),
    );
  }
}
