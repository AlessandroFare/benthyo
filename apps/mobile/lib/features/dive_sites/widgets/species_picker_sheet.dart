import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/species.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/paging.dart';
import '../../../core/widgets/app_network_image.dart';
import '../../../core/widgets/species_thumb.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../species/species_providers.dart';

class SpeciesPickerSheet extends ConsumerStatefulWidget {
  const SpeciesPickerSheet({super.key, this.scrollController});

  final ScrollController? scrollController;

  static Future<Species?> pick(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return showModalBottomSheet<Species>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: scheme.surfaceContainerHighest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.lg),
        ),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.5,
        maxChildSize: 1.0,
        expand: false,
        builder: (ctx, sc) => SpeciesPickerSheet(scrollController: sc),
      ),
    );
  }

  @override
  ConsumerState<SpeciesPickerSheet> createState() => _SpeciesPickerSheetState();
}

class _SpeciesPickerSheetState extends ConsumerState<SpeciesPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final speciesAsync = _query.isEmpty
        ? ref.watch(speciesListProvider)
        : ref.watch(speciesSearchProvider(_query));
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.md,
          top: AppSpacing.sm,
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'SPECIES',
              style: textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                letterSpacing: 1.2,
              ),
            ),
            Text('Choose a species', style: textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              decoration: const InputDecoration(
                labelText: 'Search species',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _query = value.trim()),
            ),
            const SizedBox(height: AppSpacing.sm),
            Flexible(
              child: speciesAsync.when(
                loading: () => AppSkeleton(
                  enabled: true,
                  child: ListView(
                    children: [
                      for (var i = 0; i < 5; i++)
                        Container(
                          height: 64,
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest,
                            border: Border(
                              bottom: BorderSide(color: scheme.outline),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    'Could not load species.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.error,
                    ),
                  ),
                ),
                data: (species) {
                  // No hard cap: the whole catalogue is reachable by scrolling.
                  // Each page of 50 loads as the end comes into view, the same
                  // as the species browser.
                  return NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      final catalogue = ref.read(speciesListProvider.notifier);
                      if (shouldLoadNextPage(
                        loaded: species.length,
                        pages: catalogue.pages,
                        pageSize: speciesPageSize,
                        extentAfter: notification.metrics.extentAfter,
                      )) {
                        catalogue.loadMore();
                      }
                      return false;
                    },
                    child: ListView.builder(
                      controller: widget.scrollController,
                      itemCount: species.length,
                      itemBuilder: (context, index) {
                        final s = species[index];
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => Navigator.pop(context, s),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.sm + 2,
                              ),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: scheme.outline),
                                ),
                              ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.sm),
                                    child: s.displayImageUrl != null
                                        ? AppNetworkImage(
                                            s.displayImageUrl!,
                                            width: 44,
                                            height: 44,
                                            fit: BoxFit.cover,
                                            cacheWidth: 132,
                                            errorBuilder: (_, __, ___) =>
                                                SpeciesThumb(
                                              width: 44,
                                              height: 44,
                                              variant: s.id.hashCode,
                                              group: s.critterGroupName,
                                            ),
                                          )
                                        : SpeciesThumb(
                                            width: 44,
                                            height: 44,
                                            variant: s.id.hashCode,
                                            group: s.critterGroupName,
                                          ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.displayName(),
                                          style: textTheme.bodyMedium,
                                        ),
                                        Text(
                                          s.scientificName,
                                          style: textTheme.labelSmall?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right,
                                    size: 18,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
