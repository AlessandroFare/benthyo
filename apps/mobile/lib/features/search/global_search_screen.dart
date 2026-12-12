import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/dive_site.dart';
import '../../core/models/enums.dart';
import '../../core/models/operator.dart';
import '../../core/models/species.dart';
import '../../core/settings/units.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/site_thumb.dart';
import '../../core/widgets/species_thumb.dart';
import '../../core/widgets/ui_kit.dart';
import '../dive_sites/site_hero.dart';
import '../dive_sites/dive_sites_providers.dart';
import '../dive_sites/map_explore_providers.dart';
import '../operators/operator_list_screen.dart';
import '../operators/operators_providers.dart';
import '../species/species_providers.dart';

/// One field across the three things a diver searches for, each on its own
/// tab. A species is a hub, not just a row: its card lists the sites where
/// divers have spotted it.
class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  int _tab = 0;

  /// The first screen shows the best of each list; these expand it to
  /// everything. A new query starts collapsed again.
  bool _sitesExpanded = false;
  int _centrePages = 0;
  bool _speciesExpanded = false;

  void _resetExpansion() {
    _sitesExpanded = false;
    _centrePages = 0;
    _speciesExpanded = false;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() {
        _query = value.trim();
        _resetExpansion();
      });
    });
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    setState(() {
      _query = '';
      _resetExpansion();
    });
  }

  @override
  Widget build(BuildContext context) {
    final units = ref.watch(unitsProvider);

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          MediaQuery.paddingOf(context).top + 12,
          16,
          BottomPadding.of(context, minimum: AppSpacing.xxl),
        ),
        children: [
          PageHeader(
            kicker: 'Global search',
            title: 'Find dives',
            onBack: () => context.pop(),
          ).enter(context),
          const SizedBox(height: 16),
          AppField(
            controller: _controller,
            onChanged: _onQueryChanged,
            icon: Icons.search,
            placeholder: 'e.g. Wreck Eso, Ustica, Grouper…',
            chevron: false,
            trailing: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _controller,
              builder: (context, value, _) => value.text.isEmpty
                  ? const SizedBox.shrink()
                  : GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _clear,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.close,
                          size: 18,
                          color: ink3On(context),
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 14),
          AppSegmented(
            items: const ['Sites', 'Centres', 'Species'],
            icons: const [
              Icons.scuba_diving_outlined,
              Icons.sailing_outlined,
              Icons.phishing,
            ],
            index: _tab,
            expand: true,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 18),
          // Crossfade between panels: a tab tap should not teleport the body.
          AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppDurations.base,
            switchInCurve: AppCurves.standard,
            switchOutCurve: AppCurves.standard,
            layoutBuilder: (currentChild, previousChildren) => Stack(
              alignment: Alignment.topCenter,
              children: [
                for (final child in previousChildren) child,
                if (currentChild != null) currentChild,
              ],
            ),
            child: KeyedSubtree(
              key: ValueKey(_tab),
              child: _tab == 0
                  ? _SitesPanel(
                      query: _query,
                      units: units,
                      expanded: _sitesExpanded,
                      onToggle: () =>
                          setState(() => _sitesExpanded = !_sitesExpanded),
                    )
                  : _tab == 1
                      ? _CentresPanel(
                          query: _query,
                          pages: _centrePages,
                          onShowAll: () => setState(() => _centrePages = 1),
                          onLoadMore: () => setState(() => _centrePages++),
                        )
                      : _SpeciesPanel(
                          query: _query,
                          units: units,
                          expanded: _speciesExpanded,
                          onToggle: () => setState(
                            () => _speciesExpanded = !_speciesExpanded,
                          ),
                        ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SitesPanel extends ConsumerWidget {
  const _SitesPanel({
    required this.query,
    required this.units,
    required this.expanded,
    required this.onToggle,
  });

  final String query;
  final Units units;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = query.isEmpty
        ? ref.watch(diveSitesFilteredProvider)
        : ref.watch(diveSiteSearchProvider(query));
    // The search rows carry the same counts as the Top sightings list; a site
    // missing from it simply shows no count.
    final sightingsById = {
      for (final e
          in ref.watch(topSitesProvider).valueOrNull ?? const <TopSite>[])
        e.site.id: e.sightings,
    };

    return AsyncValueWidget<List<DiveSite>>(
      value: async,
      loading: const _SearchRowsSkeleton(),
      onRetry: () => ref.invalidate(diveSiteSearchProvider(query)),
      data: (sites) {
        if (sites.isEmpty) return const _Empty(text: 'No dive sites match.');
        // Best first: the most sighted lead, and the rest is one tap away.
        final ranked = [...sites]..sort(
            (a, b) =>
                (sightingsById[b.id] ?? 0).compareTo(sightingsById[a.id] ?? 0),
          );
        final shown = query.isEmpty && !expanded ? ranked.take(5) : ranked;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ResultCount(
              query.isEmpty
                  ? (expanded
                      ? sites.length >= 1000
                          ? 'All loaded sites · first 1000'
                          : 'All ${sites.length} sites'
                      : 'Best ${shown.length} · Most sighted')
                  : '${sites.length}${sites.length >= 50 ? '+' : ''} '
                      'sites found',
            ),
            const SizedBox(height: 10),
            for (final site in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: AppCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  onTap: () => context.push('/dive-sites/${site.id}'),
                  child: Row(
                    children: [
                      SiteThumb(
                        siteType: site.siteType,
                        imageUrl: siteThumbImageUrl(site),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${site.siteType.label} · '
                                      '${units.depthRange(site.depthMin, site.depthMax)}'
                                  .toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: monoFont,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.6,
                                color: kickerOn(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _cleanSiteName(
                                site.name,
                                site.region ?? site.countryCode,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: inkOn(context),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                AppBadge(
                                  label: site.difficulty.label,
                                  tone: BadgeTone.warn,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    [
                                      site.region ?? site.countryCode,
                                      if (sightingsById[site.id] != null)
                                        '${sightingsById[site.id]} sightings',
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: ink2On(context),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        size: 16,
                        color: ink3On(context),
                      ),
                    ],
                  ),
                ),
              ),
            if (query.isEmpty && sites.length > 5) ...[
              const SizedBox(height: 2),
              AppGhostButton(
                label: expanded
                    ? 'Show fewer'
                    : sites.length >= 1000
                        ? 'Show all loaded sites'
                        : 'Show all ${sites.length} sites',
                icon: expanded ? Icons.expand_less : Icons.expand_more,
                onTap: onToggle,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _CentresPanel extends ConsumerWidget {
  const _CentresPanel({
    required this.query,
    required this.pages,
    required this.onShowAll,
    required this.onLoadMore,
  });

  final String query;

  /// 0 while collapsed; each page adds [operatorPageSize] centres.
  final int pages;
  final VoidCallback onShowAll;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (query.isNotEmpty) {
      final async = ref.watch(operatorDirectorySearchProvider(query));
      return AsyncValueWidget<List<Operator>>(
        value: async,
        loading: const _SearchRowsSkeleton(),
        onRetry: () => ref.invalidate(operatorDirectorySearchProvider(query)),
        data: (centres) {
          if (centres.isEmpty) return const _Empty(text: 'No centres match.');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ResultCount(
                '${centres.length}${centres.length >= 50 ? '+' : ''} '
                'centres found',
              ),
              const SizedBox(height: 10),
              for (final centre in centres.take(30))
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _CentreCard(centre: centre),
                ),
              if (centres.length >= 50)
                Text(
                  'Showing the first 50: refine the search to narrow it.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: ink3On(context),
                  ),
                ),
            ],
          );
        },
      );
    }

    // Opens on the claimed centres (the ones with a full profile), then pages
    // through the whole directory on request: it holds thousands of rows.
    final best = ref.watch(operatorsProvider).valueOrNull ?? const <Operator>[];
    final total = ref.watch(operatorCountProvider).valueOrNull;
    final loaded = [
      for (var page = 0; page < pages; page++)
        ref.watch(operatorPageProvider(page)),
    ];
    final last = loaded.isEmpty ? null : loaded.last.valueOrNull;
    final canLoadMore = last != null && last.length >= operatorPageSize;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ResultCount(
          pages == 0
              ? 'Featured centres · ${best.take(5).length}'
              : 'All centres${total == null ? '' : ' · $total'}',
        ),
        const SizedBox(height: 10),
        if (pages == 0) ...[
          for (final centre in best.take(5))
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: _CentreCard(centre: centre),
            ),
          AppGhostButton(
            label:
                total == null ? 'Show all centres' : 'Show all $total centres',
            icon: Icons.expand_more,
            onTap: onShowAll,
          ),
        ] else ...[
          for (final page in loaded)
            page.when(
              data: (rows) => Column(
                children: [
                  for (final centre in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: _CentreCard(centre: centre),
                    ),
                ],
              ),
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
              error: (_, __) => Text(
                'Could not load more centres.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: errOn(context),
                ),
              ),
            ),
          if (canLoadMore)
            AppGhostButton(
              label: 'Load more centres',
              icon: Icons.expand_more,
              onTap: onLoadMore,
            ),
        ],
      ],
    );
  }
}

class _CentreCard extends StatelessWidget {
  const _CentreCard({required this.centre});

  final Operator centre;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: () => context.push('/operators/${centre.id}'),
      child: Row(
        children: [
          OperatorMark(operator: centre, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        centre.name,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: inkOn(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    AppBadge(
                      label: centre.padiStoreId != null
                          ? 'PADI'
                          : centre.ssiCenterId != null
                              ? 'SSI'
                              : centre.operatorType.label,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    centre.operatorType.label,
                    if (centre.address != null) centre.address!,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: ink2On(context),
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right,
            size: 16,
            color: ink3On(context),
          ),
        ],
      ),
    );
  }
}

class _SpeciesPanel extends ConsumerWidget {
  const _SpeciesPanel({
    required this.query,
    required this.units,
    required this.expanded,
    required this.onToggle,
  });

  final String query;
  final Units units;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = query.isEmpty
        ? ref.watch(speciesListProvider)
        : ref.watch(speciesSearchProvider(query));

    return AsyncValueWidget<List<Species>>(
      value: async,
      loading: const _SearchRowsSkeleton(),
      onRetry: () => ref.invalidate(speciesSearchProvider(query)),
      data: (species) {
        if (species.isEmpty) return const _Empty(text: 'No species match.');
        final searching = query.isNotEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ResultCount(
              searching
                  ? '${species.length}${species.length >= 50 ? '+' : ''} '
                      'species'
                  : 'Guide · ${species.length} loaded',
            ),
            const SizedBox(height: 10),
            if (searching)
              // The hub is expensive (one link lookup per card), so it is the
              // answer to a search, not the whole catalogue.
              for (final item in species.take(8))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _SpeciesHubCard(species: item, units: units),
                )
            else ...[
              for (final item in species.take(expanded ? 40 : 5))
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _SpeciesRow(species: item, units: units),
                ),
              if (!expanded && species.length > 5)
                AppGhostButton(
                  label: 'Show all species',
                  icon: Icons.expand_more,
                  onTap: onToggle,
                ),
              if (expanded) ...[
                if (species.length >= speciesPageSize)
                  AppGhostButton(
                    label: 'Load more species',
                    icon: Icons.expand_more,
                    onTap: () =>
                        ref.read(speciesListProvider.notifier).loadMore(),
                  ),
                AppGhostButton(
                  label: 'Show fewer',
                  icon: Icons.expand_less,
                  onTap: onToggle,
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _SpeciesRow extends StatelessWidget {
  const _SpeciesRow({required this.species, required this.units});

  final Species species;
  final Units units;

  @override
  Widget build(BuildContext context) {
    final name = species.displayName();
    final depth = _speciesDepth(units, species);
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      onTap: () => context.push('/species/${species.id}'),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: species.displayImageUrl != null
                ? Image.network(
                    species.displayImageUrl!,
                    width: 46,
                    height: 46,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => SpeciesThumb(
                      width: 46,
                      height: 46,
                      variant: species.id.hashCode,
                      group: species.critterGroupName,
                    ),
                  )
                : SpeciesThumb(
                    width: 46,
                    height: 46,
                    variant: species.id.hashCode,
                    group: species.critterGroupName,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: inkOn(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    species.scientificName,
                    if (depth.isNotEmpty) depth,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontStyle: FontStyle.italic,
                    color: ink2On(context),
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, size: 16, color: ink3On(context)),
        ],
      ),
    );
  }
}

class _SpeciesHubCard extends ConsumerWidget {
  const _SpeciesHubCard({required this.species, required this.units});

  final Species species;
  final Units units;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final linksAsync = ref.watch(speciesHeatmapProvider(species.id));
    final links = [
      ...(linksAsync.valueOrNull ?? const <SpeciesHeatmapPoint>[]),
    ]..sort((a, b) => b.sightingCount.compareTo(a.sightingCount));
    final shown = links.take(3).toList();
    // The linked rows show the site's own art and depth, like the mockup.
    final shownIds = [for (final l in shown) l.siteId]..sort();
    final siteRows = shownIds.isEmpty
        ? const <DiveSite>[]
        : ref.watch(diveSitesByIdsProvider(shownIds.join(','))).valueOrNull ??
            const <DiveSite>[];
    final siteById = {for (final s in siteRows) s.id: s};
    final depth = _speciesDepth(units, species);
    final name = species.displayName();

    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => context.push('/species/${species.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: species.displayImageUrl != null
                      ? Image.network(
                          species.displayImageUrl!,
                          width: 58,
                          height: 58,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => SpeciesThumb(
                            width: 58,
                            height: 58,
                            variant: species.id.hashCode,
                            group: species.critterGroupName,
                          ),
                        )
                      : SpeciesThumb(
                          width: 58,
                          height: 58,
                          variant: species.id.hashCode,
                          group: species.critterGroupName,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${links.length} linked '
                        '${links.length == 1 ? 'site' : 'sites'}',
                        style: TextStyle(
                          fontFamily: monoFont,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? AppColors.signal
                              : AppColors.coralDark,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          height: 1.02,
                          color: inkOn(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          species.scientificName,
                          if (depth.isNotEmpty) depth,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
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
          if (species.description != null &&
              species.description!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Text(
                species.description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: ink2On(context),
                ),
              ),
            ),
          Divider(height: 1, thickness: 1, color: ruleOn(context)),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: SectionTitle(
              'Sites where spotted',
              trailing: links.length > shown.length
                  ? Kicker(
                      'View ${links.length}',
                      color: Theme.of(context).colorScheme.secondary,
                    )
                  : null,
            ),
          ),
          if (linksAsync.isLoading && links.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Text(
                'Loading linked sites…',
                style: TextStyle(
                  fontSize: 12.5,
                  color: ink3On(context),
                ),
              ),
            )
          else if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Text(
                'No sightings linked to a site yet.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: ink3On(context),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
              child: Column(
                children: [
                  for (final link in shown)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Material(
                        color: insetOn(context),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () =>
                              context.push('/dive-sites/${link.siteId}'),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                SiteThumb(
                                  siteType: siteById[link.siteId]?.siteType,
                                  imageUrl: siteById[link.siteId] == null
                                      ? null
                                      : siteThumbImageUrl(
                                          siteById[link.siteId]!,
                                        ),
                                  width: 34,
                                  height: 34,
                                  radius: 10,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        link.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: inkOn(context),
                                        ),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        [
                                          if (siteById[link.siteId] != null)
                                            units.depthRange(
                                              siteById[link.siteId]!.depthMin,
                                              siteById[link.siteId]!.depthMax,
                                            ),
                                          '${link.sightingCount} '
                                              '${link.sightingCount == 1 ? 'sighting' : 'sightings'}',
                                        ].join(' · '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: ink2On(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.arrow_forward,
                                  size: 14,
                                  color: ink3On(context),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

/// Imported catalogues carry junk prefixes ("? thila", "'78 Rock"): strip
/// leading non-alphanumerics so a row never opens with punctuation, and
/// fall back to the region when nothing readable remains.
String _cleanSiteName(String name, String fallback) {
  final cleaned = name.replaceFirst(RegExp(r'^[^A-Za-z0-9]+'), '').trim();
  return cleaned.isEmpty ? fallback : cleaned;
}

String _speciesDepth(Units units, Species species) {
  final min = species.minDepthM;
  final max = species.maxDepthM;
  if (min == null && max == null) return '';
  if (max == null) return units.depth(min!, decimals: 0);
  if (min == null || min <= 0) return units.depth(max);
  return units.depthRange(min, max);
}

class _ResultCount extends StatelessWidget {
  const _ResultCount(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: monoFont,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.6,
        color: ink3On(context),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(Icons.search_off, size: 28, color: ink3On(context)),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: ink2On(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ruled search rows (leading stamp, two text lines, trailing marker),
/// boned by [AppSkeleton]: same shapes and sizes as the previous list
/// skeleton this replaces.
class _SearchRowsSkeleton extends StatelessWidget {
  const _SearchRowsSkeleton();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppSkeleton(
      enabled: true,
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        itemCount: 5,
        itemBuilder: (context, index) {
          return Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm + 2,
            ),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: scheme.outline)),
            ),
            child: const Row(
              children: [
                SkeletonBox(width: 40, height: 40, radius: AppRadius.sm),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 160, height: 16),
                      SizedBox(height: AppSpacing.sm),
                      SkeletonBox(width: 100, height: 12),
                    ],
                  ),
                ),
                SkeletonBox(width: 56, height: 24, radius: AppRadius.sm),
              ],
            ),
          );
        },
      ),
    );
  }
}
