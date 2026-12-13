import 'dart:async' show Timer, unawaited;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/mascot/benthyo_mascot.dart';
import '../../core/models/life_list.dart';
import '../../core/models/species.dart';
import '../../core/navigation/tab_scroll_registry.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/num_x.dart';
import '../../core/utils/paging.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/species_thumb.dart';
import '../../core/widgets/ui_kit.dart';
import '../life_list/life_list_providers.dart';
import 'species_providers.dart';

enum _SpeciesFilter { all, seen, unseen }

/// The species on the diver's life list, fetched by id. The catalogue grid is
/// paged, so filtering the loaded page by "seen" showed zero even with nine
/// species logged.
final _seenSpeciesProvider = FutureProvider<List<Species>>((ref) async {
  final lifeList = await ref.watch(lifeListProvider.future);
  final ids = {for (final entry in lifeList) entry.speciesId}.toList();
  if (ids.isEmpty) return const [];
  final client = ref.watch(supabaseClientProvider);
  final rows = await client.from('species').select().inFilter('id', ids);
  return [
    for (final row in rows as List)
      Species.fromJson(Map<String, dynamic>.from(row as Map)),
  ];
});

/// The field guide: a collection card, the species of the day, then a photo
/// grid. Seen species are in colour; the rest are greyed with a lock, so the
/// gap in the life list is visible without opening a filter.
class SpeciesBrowserScreen extends ConsumerStatefulWidget {
  const SpeciesBrowserScreen({super.key});

  @override
  ConsumerState<SpeciesBrowserScreen> createState() =>
      _SpeciesBrowserScreenState();
}

class _SpeciesBrowserScreenState extends ConsumerState<SpeciesBrowserScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String _typed = '';
  String? _taxon;
  Timer? _debounce;
  _SpeciesFilter _filter = _SpeciesFilter.all;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// The field stays mounted above the async content, so typing never loses
  /// focus; the request itself waits for a short pause instead of firing on
  /// every letter.
  void _onQuery(String value) {
    final q = value.trim();
    setState(() => _typed = q);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted || q == _query) return;
      setState(() => _query = q);
    });
  }

  void _clearQuery() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() {
      _typed = '';
      _query = '';
    });
  }

  /// Retry/refresh the provider actually on screen: the seen list, a search,
  /// or the paged catalogue. Invalidating the catalogue while the seen list
  /// (or a search) is showing would retry nothing the user is looking at.
  void _refreshCurrent() {
    if (_query.isNotEmpty) {
      ref.invalidate(speciesSearchProvider(_query));
    } else if (_filter == _SpeciesFilter.seen) {
      ref.invalidate(_seenSpeciesProvider);
    } else {
      ref.invalidate(speciesListProvider);
    }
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
      context.push('/species/identify?path=${Uri.encodeComponent(file.path)}'),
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
      context.push('/species/identify?path=${Uri.encodeComponent(file.path)}'),
    );
  }

  List<Species> _visible(List<Species> species, Set<String> seenIds) {
    final byFilter = switch (_filter) {
      _SpeciesFilter.all => species,
      _SpeciesFilter.seen =>
        species.where((s) => seenIds.contains(s.id)).toList(),
      _SpeciesFilter.unseen =>
        species.where((s) => !seenIds.contains(s.id)).toList(),
    };
    if (_taxon == null) return byFilter;
    return byFilter.where((s) => s.critterGroupName == _taxon).toList();
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<Species>> speciesAsync;
    if (_filter == _SpeciesFilter.seen && _query.isEmpty) {
      speciesAsync = ref.watch(_seenSpeciesProvider);
    } else if (_query.isEmpty) {
      speciesAsync = ref.watch(speciesListProvider);
    } else {
      speciesAsync = ref.watch(speciesSearchProvider(_query));
    }
    final signedIn = ref.watch(currentUserProvider) != null;
    final lifeList =
        ref.watch(lifeListProvider).valueOrNull ?? const <UserLifeListEntry>[];
    final seenIds = {for (final entry in lifeList) entry.speciesId};
    final total = ref.watch(speciesCatalogueCountProvider).valueOrNull ?? 0;

    // The field lives outside the async body on purpose: switching to a search
    // provider would otherwise unmount it and drop the keyboard and focus on
    // every keystroke.
    return Column(
      children: [
        _SearchBar(
          controller: _searchController,
          query: _typed,
          onChanged: _onQuery,
          onSubmit: _openIdentify,
          onCamera: _identifyFromPhoto,
          onClear: _clearQuery,
        ),
        Expanded(
          child: AsyncValueWidget(
            value: speciesAsync,
            onRetry: _refreshCurrent,
            loading: _LoadingGrid(),
            isEmpty: (list) => list.isEmpty,
            empty: EmptyState(
              mascot: MascotMood.think,
              title: _query.isNotEmpty
                  ? 'No species match "$_query"'
                  : 'No species yet',
              subtitle: 'Try identifying from a photo with the AI engine.',
              actionLabel: 'Identify from photo',
              onAction: _identifyFromPhoto,
            ),
            data: (all) {
              // The groups present on this page: a diver can narrow to fish or
              // corals without leaving the catalogue.
              final taxa = {
                for (final s in all)
                  if (s.critterGroupName != null) s.critterGroupName!,
              }.toList()
                ..sort();
              final species = _visible(all, seenIds);
              final daily = _query.isEmpty && _filter == _SpeciesFilter.all
                  ? _speciesOfTheDay(all)
                  : null;

              return RefreshIndicator(
                color: Theme.of(context).colorScheme.secondary,
                onRefresh: () async {
                  await HapticFeedback.selectionClick();
                  _refreshCurrent();
                },
                child: NotificationListener<ScrollNotification>(
                  // Load the next page as the end comes into view, so the whole
                  // catalogue is reachable rather than the first fifty rows.
                  onNotification: (notification) {
                    if (_query.isNotEmpty) return false;
                    if (_filter != _SpeciesFilter.all) return false;
                    if (notification.metrics.axis != Axis.vertical) {
                      return false;
                    }
                    final catalogue = ref.read(speciesListProvider.notifier);
                    if (shouldLoadNextPage(
                      loaded: all.length,
                      pages: catalogue.pages,
                      pageSize: speciesPageSize,
                      extentAfter: notification.metrics.extentAfter,
                    )) {
                      catalogue.loadMore();
                    }
                    return false;
                  },
                  child: CustomScrollView(
                    controller: TabScrollRegistry.controllerFor('/species'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      if (_query.isEmpty && signedIn)
                        SliverToBoxAdapter(
                          child: _CollectionCard(
                            seen: seenIds.length,
                            total: total,
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: _FilterStrip(
                          filter: _filter,
                          signedIn: signedIn,
                          onFilter: (value) => setState(() => _filter = value),
                          onGallery: _identifyFromGallery,
                        ),
                      ),
                      if (_query.isEmpty && taxa.isNotEmpty)
                        SliverToBoxAdapter(
                          child: _TaxonStrip(
                            groups: taxa,
                            selected: _taxon,
                            onTap: (group) => setState(
                              () => _taxon = _taxon == group ? null : group,
                            ),
                          ),
                        ),
                      if (daily != null)
                        SliverToBoxAdapter(
                          child: _SpeciesOfTheDay(
                            species: daily,
                            onTap: () => context.push('/species/${daily.id}'),
                          ),
                        ),
                      if (species.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              AppSpacing.xl,
                              AppSpacing.md,
                              AppSpacing.xl,
                            ),
                            child: _filter == _SpeciesFilter.seen
                                ? EmptyState(
                                    mascot: MascotMood.think,
                                    title: 'No species seen in this page yet.',
                                    subtitle: 'Keep scrolling or log a dive.',
                                    actionLabel: 'Log a dive',
                                    onAction: () =>
                                        context.push('/dive-logs/quick'),
                                  )
                                : EmptyState(
                                    mascot: MascotMood.hello,
                                    title:
                                        'Every species on this page is already on your life list.',
                                    actionLabel: 'Show all species',
                                    onAction: () => setState(() {
                                      _filter = _SpeciesFilter.all;
                                      _taxon = null;
                                    }),
                                  ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.sm,
                            AppSpacing.md,
                            0,
                          ),
                          sliver: SliverGrid.builder(
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              mainAxisExtent: 190,
                            ),
                            itemCount: species.length,
                            itemBuilder: (context, i) {
                              final s = species[i];
                              return _SpeciesTile(
                                key: ValueKey(s.id),
                                species: s,
                                seen: seenIds.contains(s.id),
                                onTap: () => context.push('/species/${s.id}'),
                              ).enter(context, order: i);
                            },
                          ),
                        ),
                      const SliverToBoxAdapter(child: SizedBox(height: 116)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ─── Header pieces ───────────────────────────────────────────────────────────

/// The taxonomic groups of the catalogue, as a scrolling chip row.
class _TaxonStrip extends StatelessWidget {
  const _TaxonStrip({
    required this.groups,
    required this.selected,
    required this.onTap,
  });

  final List<String> groups;
  final String? selected;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      // 6px top padding + the chip's 48px hit area: the row must fit the
      // whole target, not clip its bottom edge.
      height: 54,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 6, AppSpacing.md, 0),
        scrollDirection: Axis.horizontal,
        itemCount: groups.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (context, i) {
          final group = groups[i];
          return Semantics(
            button: true,
            selected: selected == group,
            label: group,
            onTap: () => onTap(group),
            child: AppChip(
              label: group,
              selected: selected == group,
              onTap: () => onTap(group),
            ),
          );
        },
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.query,
    required this.onChanged,
    required this.onSubmit,
    required this.onCamera,
    required this.onClear,
  });

  final TextEditingController controller;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmit;
  final VoidCallback onCamera;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: cardOn(context),
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: ruleOn(context)),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.06),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: TextField(
          controller: controller,
          textInputAction: TextInputAction.search,
          onChanged: onChanged,
          onSubmitted: (_) => onSubmit(),
          decoration: InputDecoration(
            // A true label, not a hint: never floats, so it keeps the
            // single-line pill shape (same pattern as the map search).
            labelText: 'Search species',
            floatingLabelBehavior: FloatingLabelBehavior.never,
            labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: ink2On(context),
                  fontSize: 15,
                ),
            filled: false,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            prefixIcon: Icon(Icons.search, color: ink2On(context), size: 21),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (query.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.clear, size: 19),
                    onPressed: onClear,
                  ),
                IconButton(
                  tooltip: 'Identify from camera',
                  icon: const Icon(Icons.photo_camera_outlined, size: 20),
                  onPressed: onCamera,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard({required this.seen, required this.total});

  final int seen;
  final int total;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final progress = total > 0 ? (seen / total).clamp(0.0, 1.0) : 0.0;

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
      decoration: BoxDecoration(
        color: cardOn(context),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: softShadow(context),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        'YOUR COLLECTION',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelSmall?.copyWith(
                          color: AppColors.deep,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      total > 0
                          ? '${seen.humanizedCount()} / ${total.humanizedCount()}'
                          : seen.humanizedCount(),
                      style: text.displayMedium?.copyWith(
                        fontSize: 20,
                        color: AppColors.deep,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: ruleOn(context),
                    valueColor: const AlwaysStoppedAnimation(AppColors.deep),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  seen == 0
                      ? 'Log a sighting to start your life list.'
                      : '${seen.humanizedCount()} species on your life list.',
                  style: text.bodySmall?.copyWith(color: ink2On(context)),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          // Nudi keeps the count company instead of a stock fish icon.
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: BenthyoMascot(
              mood: seen > 0 ? MascotMood.hello : MascotMood.idle,
              width: 68,
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterStrip extends StatelessWidget {
  const _FilterStrip({
    required this.filter,
    required this.signedIn,
    required this.onFilter,
    required this.onGallery,
  });

  final _SpeciesFilter filter;
  final bool signedIn;
  final ValueChanged<_SpeciesFilter> onFilter;
  final VoidCallback onGallery;

  @override
  Widget build(BuildContext context) {
    final filters = [
      _SpeciesFilter.all,
      if (signedIn) ...[_SpeciesFilter.seen, _SpeciesFilter.unseen],
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          for (final value in filters) ...[
            _FilterPill(
              label: switch (value) {
                _SpeciesFilter.all => 'All',
                _SpeciesFilter.seen => 'Seen',
                _SpeciesFilter.unseen => 'To find',
              },
              selected: filter == value,
              onTap: () => onFilter(value),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          _RoundButton(
            icon: Icons.photo_library_outlined,
            tooltip: 'Identify from gallery',
            onTap: onGallery,
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: AppChip(
        label: label,
        selected: selected,
        onTap: onTap,
        height: 36,
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // AppIconButton's hit area already grows to 48dp; this gives it the
    // button role its tooltip text alone does not carry.
    return Semantics(
      button: true,
      label: tooltip,
      excludeSemantics: true,
      onTap: onTap,
      child: AppIconButton(
        icon: icon,
        tooltip: tooltip,
        onTap: onTap,
        size: 38,
        iconSize: 19,
        radius: 19,
      ),
    );
  }
}

class _SpeciesOfTheDay extends StatelessWidget {
  const _SpeciesOfTheDay({required this.species, required this.onTap});

  final Species species;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = species.displayName();
    final speciesLabel = name == species.scientificName
        ? name
        : '$name, ${species.scientificName}';
    return Semantics(
      button: true,
      label: speciesLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.hero),
            child: Material(
              color: AppColors.darkGround,
              child: InkWell(
                onTap: onTap,
                child: SizedBox(
                  height: 152,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _SpeciesPhoto(species: species, variant: name.hashCode),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            // Gate-finale render probe: eyebrow sits where
                            // the old 0.35 stop gave only ~0.4 alpha.
                            // Deepened again at close: 0.95 alpha tail,
                            // earlier stop (p5 still to re-probe on device).
                            colors: [Colors.transparent, Color(0xF2052F3A)],
                            stops: [0.15, 1],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 14,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SPECIES OF THE DAY',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: AppColors.mint,
                                    letterSpacing: 1.2,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .displayMedium
                                  ?.copyWith(
                                    color: Colors.white,
                                    // Long names ("Mosaic Longarm Octopus") must
                                    // fit two lines inside the 152px card: the
                                    // old one-line 30px style truncated them.
                                    fontSize: 24,
                                    height: 1.05,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Species grid ────────────────────────────────────────────────────────────

class _SpeciesTile extends StatelessWidget {
  const _SpeciesTile({
    super.key,
    required this.species,
    required this.seen,
    required this.onTap,
  });

  final Species species;
  final bool seen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final name = species.displayName();
    final speciesLabel = name == species.scientificName
        ? name
        : '$name, ${species.scientificName}';
    // One label for the whole tile: name + Latin, and the life-list state
    // the lock only shows visually.
    final semanticsLabel = seen
        ? '$speciesLabel. On your life list.'
        : '$speciesLabel. Not on your life list.';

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
            borderRadius: BorderRadius.circular(AppRadius.data),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 116,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Builder(
                        builder: (context) {
                          final photo = Hero(
                            tag: 'species-${species.id}',
                            child: _SpeciesPhoto(
                              species: species,
                              variant: name.hashCode,
                            ),
                          );
                          if (seen) return photo;
                          // Unseen reads as a silhouette only when there is a
                          // photograph to mute; the drawn thumb keeps its sea
                          // colours, just dimmed, instead of going flat grey.
                          if (species.displayImageUrl == null) {
                            return Opacity(opacity: 0.8, child: photo);
                          }
                          return Opacity(
                            opacity: 0.55,
                            child: ColorFiltered(
                              colorFilter: _greyscale,
                              child: photo,
                            ),
                          );
                        },
                      ),
                      if (!seen)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.88),
                            ),
                            child: const Icon(
                              Icons.lock_outline,
                              size: 14,
                              color: AppColors.ink2,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall?.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        species.scientificName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelSmall?.copyWith(
                          fontStyle: FontStyle.italic,
                          color: ink2On(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SpeciesPhoto extends StatelessWidget {
  const _SpeciesPhoto({
    required this.species,
    required this.variant,
  });

  final Species species;
  final int variant;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // SpeciesThumb positions its bubbles from the box width, so it needs
        // the resolved size rather than an infinite one from a Stack.
        final width =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 200.0;
        final height =
            constraints.maxHeight.isFinite ? constraints.maxHeight : 140.0;
        final url = species.displayImageUrl;
        if (url == null) {
          return SpeciesThumb(
            width: width,
            height: height,
            variant: variant,
            group: species.critterGroupName,
            initials: species.binomialInitials,
          );
        }
        return CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          fadeInDuration: MediaQuery.maybeDisableAnimationsOf(context) ?? false
              ? Duration.zero
              : const Duration(milliseconds: 200),
          fadeInCurve: Curves.easeOut,
          placeholder: (_, __) => SpeciesThumb(
            width: width,
            height: height,
            variant: variant,
            group: species.critterGroupName,
            initials: species.binomialInitials,
          ),
          errorWidget: (_, __, ___) => SpeciesThumb(
            width: width,
            height: height,
            variant: variant,
            group: species.critterGroupName,
            initials: species.binomialInitials,
          ),
        );
      },
    );
  }
}

class _LoadingGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(AppSpacing.md),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent: 190,
      ),
      itemCount: 6,
      // Typed like _SpeciesTile: 116px photo block over two text lines,
      // same 190px tile extent as the loaded grid.
      itemBuilder: (_, __) => AppSkeleton(
        enabled: true,
        child: Container(
          decoration: BoxDecoration(
            color: cardOn(context),
            borderRadius: BorderRadius.circular(AppRadius.data),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 116,
                child: SkeletonBox(height: 116, radius: 0),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(11, 9, 11, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 110, height: 15),
                    SizedBox(height: 4),
                    SkeletonBox(width: 76, height: 11),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Species? _speciesOfTheDay(List<Species> catalogue) {
  // First page only, so the card does not change identity while the catalogue
  // pages in behind it.
  final pool =
      catalogue.take(50).where((s) => s.displayImageUrl != null).toList();
  if (pool.isEmpty) return null;
  final now = DateTime.now();
  final day = now.difference(DateTime(now.year)).inDays;
  return pool[day % pool.length];
}

const _greyscale = ColorFilter.matrix(<double>[
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 1, 0,
]);
