import 'dart:async' show unawaited;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/navigation/tab_scroll_registry.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/paging.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/main_navigation.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/species_thumb.dart';
import '../../core/widgets/staggered_list_animation.dart';
import 'species_providers.dart';

class SpeciesBrowserScreen extends ConsumerStatefulWidget {
  const SpeciesBrowserScreen({super.key, this.embedded = false});

  /// Rendered inside the "Sea life" tab, which supplies its own app bar and
  /// navigation. Standalone, it keeps the camera/gallery actions in the bar.
  final bool embedded;

  @override
  ConsumerState<SpeciesBrowserScreen> createState() =>
      _SpeciesBrowserScreenState();
}

class _SpeciesBrowserScreenState extends ConsumerState<SpeciesBrowserScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openIdentify() {
    final query = _searchController.text.trim();
    if (query.isNotEmpty) {
      context.push('/species/identify?q=${Uri.encodeComponent(query)}');
    } else {
      context.push('/species/identify');
    }
  }

  Future<void> _identifyFromPhoto() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (file == null || !mounted) return;
    unawaited(
      context.push(
        '/species/identify?path=${Uri.encodeComponent(file.path)}',
      ),
    );
  }

  Future<void> _identifyFromGallery() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (file == null || !mounted) return;
    unawaited(
      context.push(
        '/species/identify?path=${Uri.encodeComponent(file.path)}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final speciesAsync = _query.isEmpty
        ? ref.watch(speciesListProvider)
        : ref.watch(speciesSearchProvider(_query));
    final scheme = Theme.of(context).colorScheme;

    final body = Column(
      children: [
        if (widget.embedded)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(Icons.photo_camera_outlined),
                  tooltip: 'Identify from camera',
                  onPressed: _identifyFromPhoto,
                ),
                IconButton(
                  icon: const Icon(Icons.photo_library_outlined),
                  tooltip: 'Identify from gallery',
                  onPressed: _identifyFromGallery,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search or identify species',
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
              onSubmitted: (_) => _openIdentify(),
              onChanged: (value) => setState(() => _query = value.trim()),
            ),
          ),
          Expanded(
            child: AsyncValueWidget(
              value: speciesAsync,
              onRetry: () => ref.invalidate(speciesListProvider),
              loading: ListView.builder(
                padding: const EdgeInsets.all(AppSpacing.md),
                itemCount: 8,
                itemBuilder: (_, __) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: ShimmerSkeleton(
                    child: Container(
                      height: 64,
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                    ),
                  ),
                ),
              ),
              isEmpty: (list) => list.isEmpty,
              empty: EmptyState(
                icon: Icons.travel_explore_outlined,
                title: _query.isNotEmpty
                    ? 'No species match "$_query"'
                    : 'No species yet',
                subtitle: 'Try identifying from a photo with the AI engine.',
                actionLabel: 'Identify from photo',
                onAction: _identifyFromPhoto,
              ),
              data: (species) => NotificationListener<ScrollNotification>(
                // Load the next page as the end comes into view, so the whole
                // catalogue is reachable rather than the first 100 rows.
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
                child: StaggeredListAnimation(
                  controller: TabScrollRegistry.controllerFor('/species'),
                  children: [
                    ...species.map((s) {
                      return _SpeciesRow(
                        key: ValueKey(s.id),
                        displayName: s.displayName(),
                        scientificName: s.scientificName,
                        imageUrl: s.imageUrl,
                        onTap: () => context.push('/species/${s.id}'),
                      );
                    }),
                    const SizedBox(height: AppSpacing.xl * 2),
                  ],
                ),
              ),
            ),
          ),
        ],
      );

    if (widget.embedded) return body;

    return AppScaffold(
      title: 'Species',
      showBack: false,
      bottomNavigationBar: const MainNavigationBar(currentRoute: '/species'),
      actions: [
        IconButton(
          icon: const Icon(Icons.photo_camera_outlined),
          tooltip: 'Identify from camera',
          onPressed: _identifyFromPhoto,
        ),
        IconButton(
          icon: const Icon(Icons.photo_library_outlined),
          tooltip: 'Identify from gallery',
          onPressed: _identifyFromGallery,
        ),
      ],
      body: body,
    );
  }
}

class _SpeciesRow extends StatelessWidget {
  const _SpeciesRow({
    super.key,
    required this.displayName,
    required this.scientificName,
    this.imageUrl,
    this.onTap,
  });

  final String displayName;
  final String scientificName;
  final String? imageUrl;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        focusColor: AppColors.data.withValues(alpha: 0.12),
        hoverColor: AppColors.data.withValues(alpha: 0.08),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm + 2,
          ),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.rule)),
          ),
          child: Row(
            children: [
              Hero(
                tag: 'species-img-$displayName',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: SizedBox(
                    width: 52,
                    height: 52,
                    child: imageUrl == null
                        // Every row keeps the same left edge: a species with no
                        // photograph gets the brand's deep-water tile instead
                        // of jumping left.
                        ? SpeciesThumb(
                            width: 52,
                            height: 52,
                            variant: displayName.hashCode,
                          )
                        : CachedNetworkImage(
                            imageUrl: imageUrl!,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              color: AppColors.water,
                              child: const Center(
                                child: SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            ),
                            errorWidget: (_, __, ___) => Container(
                              color: AppColors.water,
                              child: Icon(
                                Icons.image_not_supported_outlined,
                                color: ink3On(context),
                              ),
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      displayName,
                      style: Theme.of(context)
                          .textTheme
                          .headlineLarge
                          ?.copyWith(fontSize: 20),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      scientificName,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontStyle: FontStyle.italic,
                            color: ink2On(context),
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                Icons.chevron_right,
                color: ink3On(context),
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
