import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/mascot/benthyo_mascot.dart';
import '../../core/models/dive_site.dart';
import '../../core/models/enums.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/utils/num_x.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/species_thumb.dart';
import '../../core/widgets/ui_kit.dart';
import '../dive_sites/dive_sites_providers.dart';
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
  final _searchFocus = FocusNode();

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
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
    final topInset = MediaQuery.paddingOf(context).top;
    final collected = lifeListAsync.valueOrNull?.length ?? 0;

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16, topInset + 12, 16, 0),
            child: PageHeader(
              kicker: 'Your collection',
              title: 'Life List',
              onBack: () =>
                  context.canPop() ? context.pop() : context.go('/species'),
              actions: [
                AppChip(
                  label: '$collected ${collected == 1 ? 'species' : 'species'}',
                  leading: Icon(
                    Icons.emoji_events_outlined,
                    size: 15,
                    color: kickerOn(context),
                  ),
                  onTap: () => context.push('/species'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: cardOn(context),
                borderRadius: BorderRadius.circular(25),
                boxShadow: softShadow(context, y: 8, blur: 20),
              ),
              child: Row(
                children: [
                  Icon(Icons.search, size: 20, color: ink2On(context)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocus,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 15,
                        color: inkOn(context),
                      ),
                      cursorColor: AppColors.deep,
                      decoration: InputDecoration(
                        isCollapsed: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: 'Search your life list',
                        hintStyle: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 15,
                          color: ink3On(context),
                        ),
                      ),
                      onChanged: (value) =>
                          setState(() => _query = value.trim()),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      child:
                          Icon(Icons.close, size: 18, color: ink3On(context)),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  AppChip(
                    label: 'Filters',
                    selected: _filters.isNotEmpty,
                    leading: Icon(
                      Icons.tune,
                      size: 15,
                      color:
                          _filters.isNotEmpty ? Colors.white : ink2On(context),
                    ),
                    onTap: _openFilters,
                  ),
                  for (final type in _filters)
                    AppChip(
                      label: type.label,
                      trailing: Icon(
                        Icons.close,
                        size: 14,
                        color: ink2On(context),
                      ),
                      onTap: () => setState(() => _filters.remove(type)),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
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
                // The filter is by habitat (site type), and an entry only
                // stores the sites where it was seen: resolve those to types.
                final siteIds = <String>{
                  for (final e in entries) ...e.siteIds,
                }.toList()
                  ..sort();
                final siteRowsAsync = _filters.isEmpty || siteIds.isEmpty
                    ? null
                    : ref.watch(diveSitesByIdsProvider(siteIds.join(',')));
                final typeBySiteId = {
                  for (final row
                      in siteRowsAsync?.valueOrNull ?? const <DiveSite>[])
                    row.id: row.siteType,
                };
                final filterReady = _filters.isEmpty ||
                    siteIds.isEmpty ||
                    (siteRowsAsync != null && !siteRowsAsync.isLoading);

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
                  if (_filters.isNotEmpty && filterReady) {
                    final matchesType = entry.siteIds.any(
                      (id) => _filters.contains(typeBySiteId[id]),
                    );
                    if (!matchesType) return false;
                  }
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        _filters.isNotEmpty
                            ? 'No species match these filters.'
                            : 'No species match this search.',
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 14,
                          color: ink2On(context),
                        ),
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    HapticFeedback.selectionClick();
                    ref.invalidate(lifeListProvider);
                  },
                  color: AppColors.deep,
                  child: ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      10,
                      16,
                      BottomPadding.of(context, minimum: AppSpacing.xl),
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final entry = filtered[index];
                      final species = entry.species!;
                      final isNew =
                          DateTime.now().difference(entry.firstSeenAt).inDays <=
                              30;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: _LifeListRow(
                          key: ValueKey(species.id),
                          imageUrl: species.displayImageUrl,
                          displayName: species.displayName(),
                          scientificName: species.scientificName,
                          meta:
                              'First seen ${entry.firstSeenAt.formattedDate(languageCode)} · '
                              '${entry.totalSightings.humanizedCount()} '
                              '${entry.totalSightings == 1 ? 'sighting' : 'sightings'}',
                          isNew: isNew,
                          heroTag: 'species-${species.id}',
                          onTap: () => context.push('/species/${species.id}'),
                        ),
                      ).enter(context, order: index);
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
    this.isNew = false,
    this.onTap,
    this.heroTag,
  });

  final String? imageUrl;
  final String displayName;
  final String scientificName;
  final String meta;
  final bool isNew;
  final VoidCallback? onTap;

  /// Shared with the species detail hero, so the thumb flies into place.
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(10),
      radius: AppRadius.md,
      onTap: onTap,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: heroTag == null
                ? _speciesImage(context)
                : Hero(tag: heroTag!, child: _speciesImage(context)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (isNew) ...[
                      const AppBadge(label: 'New', tone: BadgeTone.ok),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Barlow',
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: inkOn(context),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  scientificName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 12.5,
                    fontStyle: FontStyle.italic,
                    color: ink2On(context),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 11.5,
                    color: ink3On(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right, size: 18, color: ink3On(context)),
        ],
      ),
    );
  }

  Widget _speciesImage(BuildContext context) {
    if (imageUrl != null) {
      return CachedNetworkImage(
        imageUrl: imageUrl!,
        width: 54,
        height: 54,
        fit: BoxFit.cover,
        placeholder: (_, __) => const SpeciesThumb(width: 54, height: 54),
        errorWidget: (_, __, ___) => const SpeciesThumb(width: 54, height: 54),
      );
    }
    return const SpeciesThumb(width: 54, height: 54);
  }
}
