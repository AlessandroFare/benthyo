import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/enums.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/ocean_tag.dart';
import '../discovery/widgets/seasonal_forecast_card.dart';
import 'similar_species_carousel.dart';
import 'species_providers.dart';

class SpeciesDetailScreen extends ConsumerWidget {
  const SpeciesDetailScreen({super.key, required this.speciesId});

  final String speciesId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final speciesAsync = ref.watch(speciesProvider(speciesId));
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return AppScaffold(
      title: 'Species',
      body: AsyncValueWidget(
        value: speciesAsync,
        data: (species) {
          if (species == null) {
            return const Center(child: Text('Species not found'));
          }
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.xl,
                  ),
                  children: [
                    if (species.imageUrl != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: CachedNetworkImage(
                          imageUrl: species.imageUrl!,
                          height: 220,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: scheme.surfaceContainerHighest,
                            child: const Center(
                              child: CircularProgressIndicator(),
                            ),
                          ),
                          errorWidget: (context, url, error) => Container(
                            color: scheme.surfaceContainerHighest,
                            child: Icon(
                              Icons.image_not_supported_outlined,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      species.displayName(),
                      style: textTheme.headlineMedium,
                    ),
                    Text(
                      species.scientificName,
                      style: textTheme.bodyMedium?.copyWith(
                        fontStyle: FontStyle.italic,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    OceanTagRow(
                      tags: [
                        if (species.critterGroupName != null)
                          OceanTag(label: species.critterGroupName!),
                        if (species.family != null)
                          OceanTag(label: species.family!),
                        if (species.conservationStatus != null)
                          OceanTag(
                            label:
                                'IUCN ${species.conservationStatus!.dbValue}',
                            color: scheme.error.withValues(alpha: 0.08),
                            textColor: scheme.error,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _ChartSection(
                      title: 'Taxonomy',
                      child: Column(
                        children: [
                          if (species.genus != null)
                            _TaxonomyRow('Genus', species.genus!),
                          _TaxonomyRow(
                            'Scientific name',
                            species.scientificName,
                          ),
                          if (species.commonName != null)
                            _TaxonomyRow('Common names', species.commonName!),
                        ],
                      ),
                    ),
                    if (species.description != null) ...[
                      const SizedBox(height: AppSpacing.lg),
                      _ChartSection(
                        title: 'Description',
                        child: Text(
                          species.description!,
                          style: textTheme.bodyMedium?.copyWith(height: 1.5),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    SeasonalForecastCard(speciesId: speciesId),
                    const SizedBox(height: AppSpacing.md),
                    SimilarSpeciesCarousel(speciesId: speciesId),
                  ],
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: scheme.surface,
                  border: Border(top: BorderSide(color: scheme.outline)),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.sm),
                              ),
                            ),
                            onPressed: () => context.push(
                              '/species/identify?q=${Uri.encodeComponent(species.scientificName)}',
                            ),
                            child: const Icon(Icons.photo_camera_outlined),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => context.push(
                              '/sightings/add?speciesId=$speciesId',
                            ),
                            child: const Text('Report sighting'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ChartSection extends StatelessWidget {
  const _ChartSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                letterSpacing: 1.2,
              ),
        ),
        const SizedBox(height: 6),
        Container(height: 1, color: scheme.outline),
        const SizedBox(height: AppSpacing.sm),
        child,
      ],
    );
  }
}

class _TaxonomyRow extends StatelessWidget {
  const _TaxonomyRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    letterSpacing: 1,
                  ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
