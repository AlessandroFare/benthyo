import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/mascot/benthyo_mascot.dart';
import '../../core/models/enums.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/utils/num_x.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/species_thumb.dart';
import 'life_list_filter_sheet.dart';
import 'life_list_providers.dart';

class LifeListScreen extends ConsumerStatefulWidget {
  const LifeListScreen({super.key});

  @override
  ConsumerState<LifeListScreen> createState() => _LifeListScreenState();
}

class _LifeListScreenState extends ConsumerState<LifeListScreen> {
  final _searchController = TextEditingController();
  Set<SiteType> _filters = {};
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openFilters() async {
    final result = await showLifeListFilterSheet(
      context: context,
      selectedTypes: _filters,
    );
    if (result != null) setState(() => _filters = result);
  }

  @override
  Widget build(BuildContext context) {
    final lifeListAsync = ref.watch(lifeListProvider);
    final languageCode = Localizations.localeOf(context).languageCode;
    final scheme = Theme.of(context).colorScheme;

    return AppScaffold(
      title: 'Life List',
      actions: [
        IconButton(
          tooltip: 'Filters',
          icon: const Icon(Icons.tune),
          onPressed: _openFilters,
        ),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search your life list',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
              ),
              onChanged: (value) => setState(() => _query = value.trim()),
            ),
          ),
          if (_filters.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: _filters
                      .map(
                        (type) => Chip(
                          label: Text(type.label),
                          onDeleted: () =>
                              setState(() => _filters.remove(type)),
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
          Expanded(
            child: AsyncValueWidget(
              value: lifeListAsync,
              onRetry: () => ref.invalidate(lifeListProvider),
              isEmpty: (entries) => entries.isEmpty,
              empty: EmptyState(
                mascot: MascotMood.idle,
                title: 'Your life list is empty',
                subtitle: 'Report sightings to build your collection.',
                actionLabel: 'Identify species',
                onAction: () => context.push('/species/identify'),
              ),
              data: (entries) {
                final filtered = entries.where((entry) {
                  final species = entry.species;
                  if (species == null) return false;
                  if (_query.isNotEmpty) {
                    final q = _query.toLowerCase();
                    final matchesName =
                        species.displayName().toLowerCase().contains(q) ||
                            species.scientificName.toLowerCase().contains(q);
                    if (!matchesName) return false;
                  }
                  return true;
                }).toList();

                return RefreshIndicator(
                  onRefresh: () async {
                    HapticFeedback.selectionClick();
                    ref.invalidate(lifeListProvider);
                  },
                  color: scheme.onSurface,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.xl,
                    ).copyWith(
                      bottom: BottomPadding.of(context, minimum: AppSpacing.xl),
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final entry = filtered[index];
                      final species = entry.species!;
                      return _LifeListRow(
                        key: ValueKey(species.id),
                        imageUrl: species.imageUrl,
                        displayName: species.displayName(),
                        scientificName: species.scientificName,
                        meta:
                            'First seen ${entry.firstSeenAt.formattedDate(languageCode)} · '
                            '${entry.totalSightings.humanizedCount()} '
                            '${entry.totalSightings == 1 ? 'sighting' : 'sightings'}',
                        onTap: () => context.push('/species/${species.id}'),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _LifeListRow extends StatelessWidget {
  const _LifeListRow({
    super.key,
    required this.imageUrl,
    required this.displayName,
    required this.scientificName,
    required this.meta,
    this.onTap,
  });

  final String? imageUrl;
  final String displayName;
  final String scientificName;
  final String meta;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: scheme.outline)),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: speciesImageUrl(context),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      scientificName,
                      style: textTheme.labelSmall?.copyWith(
                        fontStyle: FontStyle.italic,
                        color: scheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      meta,
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                Icons.chevron_right,
                color: scheme.onSurfaceVariant,
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget speciesImageUrl(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (imageUrl != null) {
      return CachedNetworkImage(
        imageUrl: imageUrl!,
        width: 56,
        height: 56,
        fit: BoxFit.cover,
        placeholder: (_, __) => Container(
          width: 56,
          height: 56,
          color: scheme.surfaceContainerHighest,
          child: const Center(
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
        errorWidget: (_, __, ___) => Container(
          width: 56,
          height: 56,
          color: scheme.surfaceContainerHighest,
          child: Icon(
            Icons.image_not_supported_outlined,
            color: scheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return const SpeciesThumb(width: 56, height: 56);
  }
}
