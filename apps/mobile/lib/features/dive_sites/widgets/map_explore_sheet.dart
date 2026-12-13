import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/models/dive_site.dart';
import '../../../core/models/enums.dart';
import '../../../core/models/nearby_site.dart';
import '../../../core/models/sighting.dart';
import '../../../core/settings/units.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/country_names.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../sightings/sightings_providers.dart';
import '../dive_sites_providers.dart';
import '../site_hero.dart';

/// Default height of the Explore sheet when open, so the chart can lift its
/// own controls above it before the sheet reports its real height.
const mapExploreSheetHeight = 198.0;

/// The Explore sheet on the chart: nearby sites and the sites with the most
/// recent sightings, with the way out to the map-free directory. Sliding the
/// nearby cards flies the chart to what is on screen; the sheet itself drags
/// between a collapsed peek, its half height and a full-height read.
/// Glyph per site type, shared by the sheet tiles and the map filter chips.
IconData siteTypeIcon(SiteType type) => switch (type) {
      SiteType.wreck => Icons.directions_boat_outlined,
      SiteType.cave => Icons.dark_mode_outlined,
      SiteType.wall => Icons.vertical_split_outlined,
      _ => Icons.waves,
    };

class MapExploreSheet extends ConsumerStatefulWidget {
  const MapExploreSheet({
    super.key,
    required this.center,
    required this.onBrowse,
    required this.onFocusSite,
    required this.onOpenSite,
    required this.onHeightChanged,
  });

  final LatLng center;
  final VoidCallback onBrowse;

  /// Called as the nearby cards move: the chart follows the card on screen.
  final ValueChanged<String> onFocusSite;

  /// A card was tapped: open the site preview.
  final ValueChanged<String> onOpenSite;

  /// The sheet's height as it is dragged, so the chart controls can lift.
  final ValueChanged<double> onHeightChanged;

  @override
  ConsumerState<MapExploreSheet> createState() => _MapExploreSheetState();
}

class _MapExploreSheetState extends ConsumerState<MapExploreSheet> {
  final _pageController = PageController(viewportFraction: 0.86);
  int _tab = 0;

  /// Null until the first layout: the heights depend on the screen and the
  /// bottom safe area.
  double? _height;
  bool _dragging = false;

  /// The map Scaffold uses `extendBody`, so its body MediaQuery already
  /// carries the floating tab bar's footprint (70 pill + 16 padding, plus
  /// the system inset) as `padding.bottom`. Do not add it again: summing it
  /// twice left an 86pt white void between the hint and the bar.
  double _bottom(BuildContext context) => MediaQuery.paddingOf(context).bottom;

  /// Collapsed: handle + hint row only — no tab buttons, no cards. The hint
  /// ("Nearby sites · pull up") disappears as soon as the sheet starts to
  /// rise; it replaces the old invisible nudge. The peek is exactly the
  /// exposed content (handle + hint, 34pt) plus the tab bar footprint, so
  /// the hint sits 2pt above the bar. Any shorter hides the handle under
  /// the bar where it cannot be grabbed.
  double _peek(BuildContext context) => 34 + _bottom(context);
  double _half(BuildContext context) => 188 + _bottom(context);
  double _full(BuildContext context) => MediaQuery.sizeOf(context).height * 0.6;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Report the real height once: the constant was only an estimate.
    // Starts collapsed: the chart owns the first frame, the sheet is one
    // pull away (hint row says so).
    if (_height == null) {
      _height = _peek(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onHeightChanged(_height!);
      });
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _setHeight(double height, {bool report = true}) {
    setState(() => _height = height);
    if (report) widget.onHeightChanged(height);
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final base = _height ?? _half(context);
    _dragging = true;
    // The map controls only need the settled height; reporting every pixel
    // would rebuild the whole chart on each frame.
    _setHeight(
      (base - details.delta.dy).clamp(_peek(context), _full(context)),
      report: false,
    );
  }

  void _onDragEnd(DragEndDetails details) {
    final h = _height ?? _half(context);
    var best = _peek(context);
    for (final candidate in [
      _peek(context),
      _half(context),
      _full(context),
    ]) {
      if ((candidate - h).abs() < (best - h).abs()) best = candidate;
    }
    setState(() => _dragging = false);
    _setHeight(best);
  }

  void _switchTab(int index) {
    if (index == _tab) return;
    setState(() => _tab = index);
    if (_pageController.hasClients) _pageController.jumpToPage(0);
  }

  /// The feed is the most recent sightings, paged; grouping it by site gives
  /// the sites divers are reporting from right now, which is the honest
  /// reading of "top sightings" without a dedicated ranking endpoint.
  List<_SightingSite> _topSites(List<SightingWithDetails> feed) {
    final bySite = <String, _SightingSite>{};
    for (final sighting in feed) {
      final id = sighting.diveSiteId;
      final name = sighting.siteName;
      if (id == null || name == null || sighting.isRemoved) continue;
      final entry = bySite[id];
      if (entry == null) {
        bySite[id] = _SightingSite(
          id: id,
          name: name,
          count: 1,
          species: {if (sighting.speciesName != null) sighting.speciesName!},
          // This sighting's own photo first, then the species display image.
          imageUrl: sighting.photoUrls.firstOrNull ?? sighting.speciesImageUrl,
        );
      } else {
        entry.count++;
        final species = sighting.speciesName;
        if (species != null) entry.species.add(species);
        entry.imageUrl = sighting.photoUrls.firstOrNull ??
            entry.imageUrl ??
            sighting.speciesImageUrl;
      }
    }
    final ranked = bySite.values.toList()
      ..sort((a, b) => b.count.compareTo(a.count));
    return ranked.take(8).toList();
  }

  @override
  Widget build(BuildContext context) {
    final units = ref.watch(unitsProvider);
    final nearbyAsync = ref.watch(nearbySitesProvider(widget.center));
    final feed = ref.watch(sightingsFeedProvider);

    final nearby = nearbyAsync.valueOrNull ?? const <NearbySite>[];
    final top = _topSites(feed.valueOrNull ?? const <SightingWithDetails>[]);
    // NearbySite only carries name and distance; the full rows behind the cards
    // add the site type, depths, difficulty and sighting count.
    final nearbyIds = [for (final site in nearby) site.id]..sort();
    final nearbyRows = nearbyIds.isEmpty
        ? const <DiveSite>[]
        : ref.watch(diveSitesByIdsProvider(nearbyIds.join(','))).valueOrNull ??
            const <DiveSite>[];
    final rowsById = {for (final row in nearbyRows) row.id: row};
    final sightingsById = {for (final entry in top) entry.id: entry.count};
    final loading = _tab == 0 ? nearbyAsync.isLoading : feed.isLoading;
    final entries = _tab == 0 ? nearby.length : top.length;
    // An error with nothing cached is not an empty chart: it gets its own
    // state beside the retry, never the "no sites yet" promise.
    final tabError = _tab == 0 ? nearbyAsync.hasError : feed.hasError;
    void retryTab() => _tab == 0
        ? ref.invalidate(nearbySitesProvider(widget.center))
        : ref.invalidate(sightingsFeedProvider);
    final height = _height ?? _half(context);
    final collapsed = height <= _peek(context) + 18;
    final reduce = MediaQuery.disableAnimationsOf(context);

    return GestureDetector(
      onVerticalDragUpdate: _onDragUpdate,
      onVerticalDragEnd: _onDragEnd,
      child: AnimatedContainer(
        // Height is layout here: settled heights drive the chart controls'
        // clearance, so a transform would desync them. Reduced motion stops
        // the animated height (instant) instead of animating it.
        duration: _dragging || reduce
            ? Duration.zero
            : const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        height: height,
        decoration: BoxDecoration(
          color: groundOn(context),
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          border: const Border(top: BorderSide(color: Color(0x2E67E0D2))),
          // The one floating shadow (03 §3), ink-tinted, mirrored upward
          // because the sheet rises from the bottom of the chart.
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.02),
              blurRadius: 0,
              spreadRadius: 1,
            ),
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, -2),
            ),
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.10),
              blurRadius: 8,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          // Clip none lets the collapsed handle's invisible 48dp hit box
          // (overlay below) reach 16dp above the sheet edge without moving
          // the bar, the hint, or the peek clearance by a pixel.
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 4),
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: ruleOn(context),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                    ),
                  ),
              // Collapsed shows only the hint; any lift swaps it for the tab
              // buttons, so the affordance never lingers once discovered.
              if (height > _peek(context) + 18) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Row(
                    children: [
                      _TabSwitch(tab: _tab, onChanged: _switchTab),
                      const Spacer(),
                      _BrowsePill(onTap: widget.onBrowse),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ] else
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.keyboard_arrow_up,
                        size: 16,
                        color: ink3On(context),
                      ),
                      const SizedBox(width: 4),
                      // Gate-finale: at textScale 2.0 this mono label alone
                      // overflowed the row by 142px. scaleDown (the nav-bar
                      // pattern) keeps one line without clipping.
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'NEARBY SITES · PULL UP',
                            style: TextStyle(
                              fontFamily: monoFont,
                              fontSize: 10.5,
                              // Gate-finale: single-line label; explicit
                              // leading keeps the peek-high column inside
                              // its 34px at textScale 2.0.
                              height: 1.0,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.8,
                              color: ink3On(context),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: height < _half(context) - 40
                    // Collapsed: the cards would overflow a peek-high body.
                    ? const SizedBox.shrink()
                    : loading && entries == 0
                        ? const _SheetSkeleton()
                        : entries == 0
                            ? tabError
                                ? _ErrorHint(
                                    text: _tab == 0
                                        ? "Couldn't load sites near this spot."
                                        : "Couldn't load recent sightings.",
                                    onRetry: retryTab,
                                  )
                                : _EmptyHint(
                                    tab: _tab,
                                    onBrowse: widget.onBrowse,
                                  )
                            : LayoutBuilder(
                                builder: (context, constraints) {
                                  // Above half height the cards are a grid,
                                  // the mockup's reading view; half open they
                                  // stay a swiping carousel. The grid used to
                                  // need 520 px of width, so on a phone it
                                  // never appeared and the card stretched to
                                  // the whole sheet instead.
                                  final full = height > _half(context) + 40;
                                  if (!full) {
                                    return PageView.builder(
                                      key: ValueKey(_tab),
                                      controller: _pageController,
                                      itemCount: entries,
                                      padEnds: false,
                                      onPageChanged: (index) {
                                        final id = _tab == 0
                                            ? nearby[index].id
                                            : top[index].id;
                                        widget.onFocusSite(id);
                                      },
                                      itemBuilder: (context, index) => Padding(
                                        padding: EdgeInsets.only(
                                          left: index == 0 ? 16 : 0,
                                          right: 10,
                                          bottom: 10,
                                        ),
                                        // The card keeps its own height: a
                                        // PageView forces its pages to the
                                        // viewport size, which ballooned the
                                        // card while the sheet was dragged up.
                                        child: Align(
                                          alignment: Alignment.topCenter,
                                          child: _tab == 0
                                              ? _NearbyCard(
                                                  site: nearby[index],
                                                  units: units,
                                                  details: rowsById[
                                                      nearby[index].id],
                                                  sightings: sightingsById[
                                                      nearby[index].id],
                                                  onTap: () =>
                                                      widget.onOpenSite(
                                                    nearby[index].id,
                                                  ),
                                                )
                                              : _SightingCard(
                                                  site: top[index],
                                                  onTap: () =>
                                                      widget.onOpenSite(
                                                    top[index].id,
                                                  ),
                                                ),
                                        ),
                                      ),
                                    );
                                  }
                                  final columns = (constraints.maxWidth / 280)
                                      .floor()
                                      .clamp(1, 4);
                                  return GridView.builder(
                                    key: ValueKey('grid-$_tab'),
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      0,
                                      16,
                                      10,
                                    ),
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: columns,
                                      mainAxisExtent: 92,
                                      crossAxisSpacing: 10,
                                      mainAxisSpacing: 10,
                                    ),
                                    itemCount: entries,
                                    itemBuilder: (context, index) => _tab == 0
                                        ? _NearbyCard(
                                            site: nearby[index],
                                            units: units,
                                            details: rowsById[nearby[index].id],
                                            sightings:
                                                sightingsById[nearby[index].id],
                                            onTap: () => widget.onOpenSite(
                                              nearby[index].id,
                                            ),
                                          )
                                        : _SightingCard(
                                            site: top[index],
                                            onTap: () => widget.onOpenSite(
                                              top[index].id,
                                            ),
                                          ),
                                  );
                                },
                              ),
              ),
                ],
              ),
              if (collapsed)
                Positioned(
                  top: -16,
                  left: 0,
                  right: 0,
                  height: 48,
                  child: Semantics(
                    button: true,
                    label: 'Show nearby sites',
                    onTap: () => _setHeight(_half(context)),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _setHeight(_half(context)),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A site ranked by how many recent sightings named it.
class _SightingSite {
  _SightingSite({
    required this.id,
    required this.name,
    required this.count,
    required this.species,
    this.imageUrl,
  });

  final String id;
  final String name;
  int count;
  final Set<String> species;
  String? imageUrl;

  String get speciesLine => species.take(3).join(', ');
}

class _TabSwitch extends StatelessWidget {
  const _TabSwitch({required this.tab, required this.onChanged});

  final int tab;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const labels = ['Nearby', 'Top sightings'];
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Container(
      // 48 hit box + the 3px shell padding; the pills inside stay visual.
      height: 54,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: insetOn(context),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: ruleOn(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < labels.length; i++)
            Semantics(
              button: true,
              selected: i == tab,
              label: labels[i],
              onTap: () => onChanged(i),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
              // Visual pill stays 38 tall; the hit box grows to 48 (03 §3).
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Center(
                  child: AnimatedContainer(
                    duration: reduce
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    constraints: const BoxConstraints(minHeight: 32),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == tab ? AppColors.deep : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Text(
                      labels[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall!.copyWith(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: i == tab ? Colors.white : ink2On(context),
                          ),
                    ),
                  ),
                ),
              ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BrowsePill extends StatelessWidget {
  const _BrowsePill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Browse all sites',
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // Visual pill stays 38 tall; the hit box grows to 48 (03 §3).
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            child: Container(
              height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.full),
              border: Border.all(color: ruleOn(context)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.grid_view_outlined, size: 15, color: inkOn(context)),
                const SizedBox(width: 6),
                Text(
                  'Browse',
                  style: Theme.of(context).textTheme.bodySmall!.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: inkOn(context),
                      ),
                ),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NearbyCard extends StatelessWidget {
  const _NearbyCard({
    required this.site,
    required this.units,
    required this.onTap,
    this.details,
    this.sightings,
  });

  final NearbySite site;
  final Units units;
  final VoidCallback onTap;

  /// The full row for this site, when it has loaded: type, depth, difficulty.
  final DiveSite? details;
  final int? sightings;

  /// Six sea gradients: a list of sites should not be the same tile repeated.
  static const _palettes = [
    [Color(0xFF0B3F52), Color(0xFF0E7C86)],
    [Color(0xFF0A2436), Color(0xFF175A7A)],
    [Color(0xFF122E2A), Color(0xFF1C6B5E)],
    [Color(0xFF14243A), Color(0xFF3A5A8A)],
    [Color(0xFF2E1A14), Color(0xFF7A3A2A)],
    [Color(0xFF241B3A), Color(0xFF4A3A8A)],
  ];

  @override
  Widget build(BuildContext context) {
    final palette = _palettes[site.id.hashCode.abs() % _palettes.length];
    final row = details;
    final count = sightings;
    final meta = row == null
        ? site.region ?? countryName(site.countryCode)
        : [
            site.region ?? countryName(site.countryCode),
            row.siteType.label,
            units.depthRange(row.depthMin, row.depthMax),
            row.difficulty.label,
          ].join(' · ');
    final tile = _ArtTile(
      icon: row == null
          ? Icons.scuba_diving_outlined
          : siteTypeIcon(row.siteType),
      gradient: palette,
    );
    // Catalogue photo when the row carries one; the drawn tile otherwise.
    final heroUrl = row == null ? null : siteThumbImageUrl(row);
    final art = heroUrl == null
        ? tile
        : ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Image.network(
              heroUrl,
              width: 64,
              height: 64,
              fit: BoxFit.cover,
              semanticLabel: row?.heroImageUrl != null
                  ? 'Photo of ${site.name}'
                  : 'Satellite view of ${site.name}',
              errorBuilder: (_, __, ___) => tile,
            ),
          );
    return _SheetCard(
      onTap: onTap,
      overline: count == null
          ? '${units.distanceKm(site.distanceM / 1000)} away'
          : '$count sightings · '
              '${units.distanceKm(site.distanceM / 1000)} away',
      overlineColor: kickerOn(context),
      title: site.name,
      meta: meta,
      trailing: Icon(
        Icons.chevron_right,
        size: 18,
        color: ink3On(context),
      ),
      art: art,
    );
  }
}

class _SightingCard extends StatelessWidget {
  const _SightingCard({
    required this.site,
    required this.onTap,
  });

  final _SightingSite site;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _SheetCard(
      onTap: onTap,
      overline:
          '${site.count} recent ${site.count == 1 ? 'sighting' : 'sightings'}',
      // accentText, not coralDark: 4.92 PASS vs 3.40 FAIL on white (04 §1).
      overlineColor: AppColors.accentText,
      title: site.name,
      meta: site.speciesLine.isEmpty ? 'Sightings this week' : site.speciesLine,
      trailing: Icon(
        Icons.arrow_forward,
        size: 16,
        color: ink3On(context),
      ),
      art: site.imageUrl == null
          ? const _ArtTile(
              icon: Icons.phishing,
              gradient: [Color(0xFF0B3A44), Color(0xFF146B7D)],
            )
          : ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Image.network(
                site.imageUrl!,
                width: 64,
                height: 64,
                fit: BoxFit.cover,
                semanticLabel: 'Photo of ${site.name}',
                errorBuilder: (_, __, ___) => const _ArtTile(
                  icon: Icons.phishing,
                  gradient: [Color(0xFF0B3A44), Color(0xFF146B7D)],
                ),
              ),
            ),
    );
  }
}

class _SheetCard extends StatelessWidget {
  const _SheetCard({
    required this.onTap,
    required this.overline,
    required this.overlineColor,
    required this.title,
    required this.meta,
    required this.trailing,
    required this.art,
  });

  final VoidCallback onTap;
  final String overline;
  final Color overlineColor;
  final String title;
  final String meta;
  final Widget trailing;
  final Widget art;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title. $meta',
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: cardOn(context),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: ruleOn(context)),
        ),
        child: Row(
          children: [
            art,
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    overline.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: monoFont,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                      color: overlineColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium!.copyWith(
                          fontSize: 16,
                          color: inkOn(context),
                        ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    meta,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                          color: ink2On(context),
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            trailing,
          ],
          ),
        ),
      ),
    );
  }
}

class _ArtTile extends StatelessWidget {
  const _ArtTile({required this.icon, required this.gradient});

  final IconData icon;
  final List<Color> gradient;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradient,
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Icon(icon, size: 26, color: AppColors.data),
    );
  }
}

/// Typed loading placeholder shaped like the cards it stands in for:
/// 64dp art tile + three text lines, boned by AppSkeleton. Dummy strings
/// are paint only and semantics are excluded.
class _SheetSkeleton extends StatelessWidget {
  const _SheetSkeleton();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    Widget card() => Container(
          height: 80,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: cardOn(context),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: ruleOn(context)),
          ),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: insetOn(context),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '0 sightings · away',
                      maxLines: 1,
                      style: textTheme.bodySmall!.copyWith(
                        color: ink2On(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Site name',
                      maxLines: 1,
                      style: textTheme.titleMedium!.copyWith(
                        fontSize: 16,
                        color: inkOn(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Region · Reef · 10 m · Easy',
                      maxLines: 1,
                      style: textTheme.bodySmall!.copyWith(
                        color: ink2On(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
    return ExcludeSemantics(
      child: AppSkeleton(
        enabled: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Column(
            children: [
              card(),
              const SizedBox(height: 10),
              card(),
            ],
          ),
        ),
      ),
    );
  }
}

/// True empty for a tab: the nearby one names the spot and offers the way
/// out that already exists (Browse); sightings has no next step to offer.
class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.tab, required this.onBrowse});

  final int tab;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    return _StateBlock(
      text: tab == 0
          ? 'No dive sites near this spot yet.'
          : 'No sightings reported yet.',
      actionLabel: tab == 0 ? 'Browse all sites' : null,
      onAction: tab == 0 ? onBrowse : null,
    );
  }
}

/// Load failure with nothing cached: says what failed, how to fix it, and
/// retries the provider behind the current tab only.
class _ErrorHint extends StatelessWidget {
  const _ErrorHint({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return _StateBlock(
      text: text,
      subtitle: 'Check your connection and try again.',
      actionLabel: 'Try again',
      onAction: onRetry,
    );
  }
}

class _StateBlock extends StatelessWidget {
  const _StateBlock({
    required this.text,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String text;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text,
              style: Theme.of(context).textTheme.bodySmall!.copyWith(
                    color: ink2On(context),
                  ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle!,
                style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      color: ink3On(context),
                    ),
              ),
            ],
            if (actionLabel != null && onAction != null)
              Semantics(
                button: true,
                label: actionLabel!,
                onTap: onAction,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onAction,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        actionLabel!,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall!
                            .copyWith(
                              fontWeight: FontWeight.w600,
                              color: AppColors.accentText,
                            ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
