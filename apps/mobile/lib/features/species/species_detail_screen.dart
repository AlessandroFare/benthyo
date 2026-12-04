import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/enums.dart';
import '../../core/models/species.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/string_x.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/ocean_tag.dart';
import '../discovery/widgets/seasonal_forecast_card.dart';
import 'similar_species_carousel.dart';
import 'species_providers.dart';

/// "Photo: author · licence", dropping the licence when the author string
/// already repeats it (species.blue writes "… / Wikimedia Commons (CC BY-SA 4.0)").
/// CC BY / CC BY-SA require naming the author wherever the photo is shown.
String? _imageCredit(Species species) {
  final author = (species.imageAttribution ?? '').trim();
  final license = (species.imageLicense ?? '').trim();
  final noun = species.imageSource == 'wikimedia_illustration'
      ? 'Illustration'
      : 'Photo';
  if (author.isEmpty && license.isEmpty) return null;
  if (author.isEmpty) return license;
  final squash = (String s) =>
      s.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');
  if (license.isEmpty || squash(author).contains(squash(license))) {
    return '$noun: $author';
  }
  return '$noun: $author · $license';
}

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
          final credit = _imageCredit(species);
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(
                    top: AppSpacing.md,
                    bottom: AppSpacing.xl,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                    if (species.imageUrl != null) ...[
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
                      if (credit != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            credit,
                            style: textTheme.labelSmall?.copyWith(
                              color: ink3On(context),
                            ),
                          ),
                        ),
                    ],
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
                          if (species.genus.isUsable)
                            _TaxonomyRow('Genus', species.genus!),
                          _TaxonomyRow(
                            'Scientific name',
                            species.scientificName,
                          ),
                          if (species.commonName.isUsable)
                            _TaxonomyRow('Common names', species.commonName!),
                        ],
                      ),
                    ),
                    if (species.description?.trim().isNotEmpty ?? false) ...[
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
                        ],
                      ),
                    ),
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
