import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/models/dive_site.dart';
import 'site_hero.dart';
import '../../core/models/enums.dart';
import '../../core/models/nearby_site.dart';
import '../../core/models/operator.dart';
import '../../core/settings/saved_sites.dart';
import '../../core/settings/units.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/country_names.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/main_navigation.dart';
import '../../core/widgets/site_thumb.dart';
import '../../core/widgets/ui_kit.dart';
import '../operators/operators_providers.dart';
import 'dive_sites_providers.dart';

/// The Explore tab without the map: nearby, saved, the whole catalogue and the
/// centres, with a quick way back to the chart. The map sheet's "Browse" opens
/// it, so a diver who cannot place a site on the chart still finds it here.
class ExploreDirectoryScreen extends ConsumerStatefulWidget {
  const ExploreDirectoryScreen({super.key, this.latitude, this.longitude});

  /// The chart centre the map handed over, so "nearby" means near what the
  /// diver was looking at. Null when the page is opened on its own.
  final double? latitude;
  final double? longitude;

  @override
  ConsumerState<ExploreDirectoryScreen> createState() =>
      _ExploreDirectoryScreenState();
}

class _ExploreDirectoryScreenState
    extends ConsumerState<ExploreDirectoryScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  /// Nearby is two lists behind one section: sites or centres.
  int _nearbyTab = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matches(String? text) =>
      _query.isEmpty || (text ?? '').toLowerCase().contains(_query);

  /// The list behind an async value, typed: site search is exposed as a
  /// dynamic list by the repository.
  List<DiveSite> _sites(AsyncValue<Object?> async) {
    final value = async.valueOrNull;
    if (value is! List) return const [];
    return value.whereType<DiveSite>().toList();
  }

  @override
  Widget build(BuildContext context) {
    final savedAsync = ref.watch(savedDiveSitesProvider);
    final sitesAsync = ref.watch(diveSitesFilteredProvider);
    final savedIds = ref.watch(savedSitesProvider);
    final units = ref.watch(unitsProvider);
    final center = widget.latitude != null && widget.longitude != null
        ? LatLng(widget.latitude!, widget.longitude!)
        : null;

    final nearby = (center == null
            ? const <NearbySite>[]
            : ref.watch(nearbySitesProvider(center)).valueOrNull ??
                const <NearbySite>[])
        .where((s) => _matches(s.name) || _matches(s.region))
        .toList();
    final topAll = ref.watch(topSitesProvider).valueOrNull ?? const <TopSite>[];
    final topSites = topAll
        .where((e) => _matches(e.site.name) || _matches(e.site.region))
        .toList();
    // NearbySite carries only name and distance: the full rows add the site
    // type, depth and difficulty the cards show.
    final nearbyIds = [for (final s in nearby) s.id]..sort();
    final nearbyRows = nearbyIds.isEmpty
        ? const <DiveSite>[]
        : ref.watch(diveSitesByIdsProvider(nearbyIds.join(','))).valueOrNull ??
            const <DiveSite>[];
    final rowsById = {for (final row in nearbyRows) row.id: row};
    final sightingsById = {for (final e in topAll) e.site.id: e.sightings};
    final saved = _sites(savedAsync)
        .where((s) => _matches(s.name) || _matches(s.region))
        .toList();
    final sites = _sites(sitesAsync)
        .where((s) => _matches(s.name) || _matches(s.region))
        .toList();
    // "Nearby" is what its header says: within 100 km of the chart centre.
    // The centre pins on the chart are the whole listed directory (unclaimed
    // imports included), so the list reads the same source and then fetches
    // the full rows for the ids that fall inside the radius. It used to be
    // the handful of claimed operators, which put 7 unrelated centres under a
    // "Within 100 km" title.
    const distance = Distance();
    final origin = center;
    double? kmFrom(LatLng point) => origin == null
        ? null
        : distance.as(LengthUnit.Meter, origin, point) / 1000;
    final centrePoints = ref.watch(operatorMapPointsProvider).valueOrNull ??
        const <OperatorMapPoint>[];
    final nearCentreIds = [
      for (final point in centrePoints)
        if ((kmFrom(point.location) ?? double.infinity) <= 100) point.id,
    ]..sort();
    final centreRows = ref
            .watch(operatorsByIdsProvider(nearCentreIds.join(',')))
            .valueOrNull ??
        const <Operator>[];
    double km(Operator o) {
      final loc = o.location;
      if (origin == null || loc == null) return double.infinity;
      return distance.as(LengthUnit.Meter, origin, loc) / 1000;
    }

    final centres = centreRows
        .where((o) => _matches(o.name) || _matches(o.address))
        .toList()
      ..sort((a, b) => km(a).compareTo(km(b)));

    // Offline used to look like an empty catalogue: every section just
    // vanished. If the main reads failed and there is nothing to show, say so
    // with a retry instead of the bare headers.
    final loadFailed = sitesAsync.hasError &&
        saved.isEmpty &&
        nearby.isEmpty &&
        centres.isEmpty;

    void retryAll() {
      ref.invalidate(diveSitesFilteredProvider);
      ref.invalidate(savedDiveSitesProvider);
      ref.invalidate(topSitesProvider);
      ref.invalidate(operatorMapPointsProvider);
      if (center != null) {
        ref.invalidate(nearbySitesProvider(center));
      }
    }

    return Scaffold(
      bottomNavigationBar: const MainNavigationBar(currentRoute: '/map'),
      body: RefreshIndicator(
        color: Theme.of(context).colorScheme.secondary,
        onRefresh: () async {
          await HapticFeedback.selectionClick();
          retryAll();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top + 12,
            16,
            BottomPadding.of(context, minimum: AppSpacing.xl),
          ),
          children: [
            PageHeader(
              kicker: center == null
                  ? 'Explore'
                  : '${center.latitude.abs().toStringAsFixed(2)}°'
                      '${center.latitude >= 0 ? 'N' : 'S'} · '
                      '${center.longitude.abs().toStringAsFixed(2)}°'
                      '${center.longitude >= 0 ? 'E' : 'W'}',
              title: 'Dive sites',
              onBack: () =>
                  context.canPop() ? context.pop() : context.go('/map'),
              actions: [
                AppChip(
                  label: 'Map',
                  leading: Icon(
                    Icons.map_outlined,
                    size: 15,
                    color: ink2On(context),
                  ),
                  onTap: () => context.go('/map'),
                ),
              ],
            ).enter(context),
            const SizedBox(height: 16),
            // Filters the page in place; the three-entity search lives on its
            // own page, reached from each section's link.
            AppField(
              controller: _searchController,
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              icon: Icons.search,
              placeholder: 'Filter this page: sites, centres…',
              chevron: false,
              trailing: _query.isEmpty
                  ? null
                  : GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      child:
                          Icon(Icons.close, size: 18, color: ink3On(context)),
                    ),
            ),
            if (loadFailed) ...[
              const SizedBox(height: 16),
              AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.cloud_off_outlined,
                      size: 28,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "Couldn't load the catalogue",
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: inkOn(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Check your connection and try again. '
                      'Sites you opened before stay available offline.',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 13.5,
                        color: ink2On(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppGhostButton(
                      label: 'Try again',
                      icon: Icons.refresh,
                      expand: false,
                      onTap: retryAll,
                    ),
                  ],
                ),
              ),
            ],
            if (nearby.isNotEmpty || centres.isNotEmpty) ...[
              const SizedBox(height: 22),
              SectionTitle(
                'Nearby',
                kicker: 'Within 100 km',
                trailing: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => context.push('/search'),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Kicker(
                        'See all',
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        Icons.arrow_forward,
                        size: 13,
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              AppSegmented(
                items: [
                  'Sites · ${nearby.length}',
                  'Centres · ${centres.length}',
                ],
                index: _nearbyTab,
                expand: true,
                onChanged: (i) => setState(() => _nearbyTab = i),
              ),
              const SizedBox(height: 12),
              if (_nearbyTab == 0)
                nearby.isEmpty
                    ? const _EmptyLine(
                        text: 'No sites within 100 km of this spot.',
                      )
                    : SizedBox(
                        height: 150,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: nearby.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 10),
                          itemBuilder: (context, i) => SizedBox(
                            width: 250,
                            child: _NearbyCard(
                              site: nearby[i],
                              units: units,
                              details: rowsById[nearby[i].id],
                              sightings: sightingsById[nearby[i].id],
                              saved: savedIds.contains(nearby[i].id),
                              onSaved: () => ref
                                  .read(savedSitesProvider.notifier)
                                  .toggle(nearby[i].id),
                            ),
                          ),
                        ),
                      )
              else
                centres.isEmpty
                    ? const _EmptyLine(
                        text: 'No centres within 100 km of this spot.',
                      )
                    : Column(
                        children: [
                          for (final centre in centres.take(6))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 9),
                              child: _CentreRow(centre: centre),
                            ),
                          if (centres.length > 6)
                            AppGhostButton(
                              label: 'All ${centres.length} centres',
                              icon: Icons.expand_more,
                              onTap: () => context.push('/operators'),
                            ),
                        ],
                      ),
            ],
            if (topSites.isNotEmpty) ...[
              const SizedBox(height: 22),
              SectionTitle(
                'Best dive sites',
                kicker: 'Most sighted',
                trailing: Kicker('${topSites.length}', color: ink3On(context)),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < topSites.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: _SiteRow(
                    site: topSites[i].site,
                    units: units,
                    saved: savedIds.contains(topSites[i].site.id),
                    onSaved: () => ref
                        .read(savedSitesProvider.notifier)
                        .toggle(topSites[i].site.id),
                    trailing: _SightingPill(count: topSites[i].sightings),
                  ).enter(context, order: i),
                ),
            ],
            if (saved.isNotEmpty) ...[
              const SizedBox(height: 22),
              SectionTitle(
                'Saved sites',
                kicker: 'Bookmarks · ${saved.length}',
                trailing: AppChip(
                  label: 'Manage',
                  onTap: () => context.push('/saved-sites'),
                ),
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = (constraints.maxWidth - 10) / 2;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final site in saved.take(4))
                        SizedBox(
                          width: width,
                          height: 128,
                          child: _SiteCard(
                            site: site,
                            units: units,
                            saved: true,
                            onSaved: () => ref
                                .read(savedSitesProvider.notifier)
                                .toggle(site.id),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
            if (_query.isNotEmpty &&
                nearby.isEmpty &&
                centres.isEmpty &&
                topSites.isEmpty &&
                saved.isEmpty &&
                sites.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 28),
                child: Column(
                  children: [
                    Icon(Icons.search_off, size: 28, color: ink3On(context)),
                    const SizedBox(height: 8),
                    Text(
                      'Nothing matches "$_query".',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 14,
                        color: ink2On(context),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NearbyCard extends StatelessWidget {
  const _NearbyCard({
    required this.site,
    required this.units,
    required this.saved,
    required this.onSaved,
    this.details,
    this.sightings,
  });

  final NearbySite site;
  final Units units;
  final bool saved;
  final VoidCallback onSaved;
  final DiveSite? details;
  final int? sightings;

  @override
  Widget build(BuildContext context) {
    final row = details;
    final count = sightings;
    // Pictured like the other site cards once the full row has loaded:
    // catalogue photo, else the satellite view of the point.
    final hero = row == null ? null : siteCardImageUrl(row);
    final onPhoto = hero != null;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AppBadge(
              label: units.distanceKm(site.distanceM / 1000),
              icon: Icons.near_me_outlined,
            ),
            const Spacer(),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSaved,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  saved ? Icons.bookmark : Icons.bookmark_border,
                  size: 18,
                  color: saved
                      ? AppColors.signal
                      : onPhoto
                          ? Colors.white
                          : ink3On(context),
                ),
              ),
            ),
          ],
        ),
        const Spacer(),
        Text(
          site.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Barlow Condensed',
            fontSize: 21,
            fontWeight: FontWeight.w700,
            height: 1.05,
            color: onPhoto ? Colors.white : inkOn(context),
            shadows: onPhoto
                ? const [Shadow(color: Color(0x8C000000), blurRadius: 8)]
                : null,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          row == null
              ? site.region ?? countryName(site.countryCode)
              : '${row.siteType.label} · '
                  '${units.depthRange(row.depthMin, row.depthMax)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 12.5,
            color: onPhoto
                ? Colors.white.withValues(alpha: 0.85)
                : ink2On(context),
          ),
        ),
        if (row != null) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              AppBadge(label: row.difficulty.label, tone: BadgeTone.warn),
              if (count != null) ...[
                const SizedBox(width: 6),
                AppBadge(
                  label: '$count',
                  tone: BadgeTone.ok,
                  icon: Icons.visibility_outlined,
                ),
              ],
            ],
          ),
        ],
      ],
    );
    return AppCard(
      padding: onPhoto ? EdgeInsets.zero : const EdgeInsets.all(12),
      onTap: () => context.push('/dive-sites/${site.id}'),
      child: onPhoto
          ? ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    hero,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x26000000), Color(0xB3000000)],
                        stops: [0.3, 1],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: content,
                  ),
                  if (row?.heroImageUrl == null)
                    const Positioned(
                      right: 6,
                      bottom: 4,
                      child: Text(
                        'Esri',
                        style: TextStyle(
                          fontSize: 8,
                          color: Color(0xB3FFFFFF),
                        ),
                      ),
                    ),
                ],
              ),
            )
          : content,
    );
  }
}

class _SiteCard extends StatelessWidget {
  const _SiteCard({
    required this.site,
    required this.units,
    required this.saved,
    required this.onSaved,
  });

  final DiveSite site;
  final Units units;
  final bool saved;
  final VoidCallback onSaved;

  @override
  Widget build(BuildContext context) {
    // Every card is pictured: catalogue photo when one exists, else the
    // satellite view of the point (credited in the corner).
    final hero = siteCardImageUrl(site);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AppBadge(
              label: units.depthRange(site.depthMin, site.depthMax),
              icon: Icons.water,
            ),
            const Spacer(),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSaved,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  saved ? Icons.bookmark : Icons.bookmark_border,
                  size: 18,
                  color: saved ? AppColors.signal : Colors.white,
                ),
              ),
            ),
          ],
        ),
        const Spacer(),
        Text(
          site.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'Barlow Condensed',
            fontSize: 21,
            fontWeight: FontWeight.w700,
            height: 1.05,
            color: Colors.white,
            shadows: [Shadow(color: Color(0x8C000000), blurRadius: 8)],
          ),
        ),
        const SizedBox(height: 3),
        Text(
          site.region ?? site.countryCode,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 12.5,
            color: Colors.white.withValues(alpha: 0.85),
          ),
        ),
      ],
    );
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => context.push('/dive-sites/${site.id}'),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              hero,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x26000000), Color(0xB3000000)],
                  stops: [0.3, 1],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: content,
            ),
            if (site.heroImageUrl == null)
              const Positioned(
                right: 6,
                bottom: 4,
                child: Text(
                  'Esri',
                  style: TextStyle(
                    fontSize: 8,
                    color: Color(0xB3FFFFFF),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Imported catalogues carry junk prefixes ("? thila"): strip leading
/// non-alphanumerics so a row never opens with punctuation.
String _cleanSiteName(String name, String fallback) {
  final cleaned = name.replaceFirst(RegExp(r'^[^A-Za-z0-9]+'), '').trim();
  return cleaned.isEmpty ? fallback : cleaned;
}

class _SiteRow extends StatelessWidget {
  const _SiteRow({
    required this.site,
    required this.units,
    required this.saved,
    required this.onSaved,
    this.trailing,
  });

  final DiveSite site;
  final Units units;
  final bool saved;
  final VoidCallback onSaved;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: () => context.push('/dive-sites/${site.id}'),
      child: Row(
        children: [
          SiteThumb(siteType: site.siteType, imageUrl: siteThumbImageUrl(site)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _cleanSiteName(site.name, site.region ?? site.countryCode),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: inkOn(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  // With the sightings pill beside it, the depth fragment
                  // only earns an ellipsis; region alone reads clean and
                  // the type glyph is already in the thumb.
                  trailing == null
                      ? '${site.region ?? site.countryCode} · '
                          '${site.siteType.label} · '
                          '${units.depthRange(site.depthMin, site.depthMax)}'
                      : (site.region ?? site.countryCode),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 12.5,
                    color: ink2On(context),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    AppBadge(
                      label: site.difficulty.label,
                      tone: BadgeTone.warn,
                    ),
                    if (site.verified) ...[
                      const SizedBox(width: 6),
                      const AppBadge(
                        label: 'Verified',
                        tone: BadgeTone.ok,
                        icon: Icons.verified_outlined,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (trailing != null) ...[
            trailing!,
            const SizedBox(width: 6),
          ],
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onSaved,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                saved ? Icons.bookmark : Icons.bookmark_border,
                size: 18,
                color: saved ? AppColors.signal : ink3On(context),
              ),
            ),
          ),
          Icon(Icons.chevron_right, size: 16, color: ink3On(context)),
        ],
      ),
    );
  }
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Barlow',
          fontSize: 13.5,
          color: ink2On(context),
        ),
      ),
    );
  }
}

class _SightingPill extends StatelessWidget {
  const _SightingPill({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: insetOn(context),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Text(
        '$count sightings',
        style: TextStyle(
          fontFamily: monoFont,
          fontSize: 9.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
          color: kickerOn(context),
        ),
      ),
    );
  }
}

class _CentreRow extends StatelessWidget {
  const _CentreRow({required this.centre});

  final Operator centre;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: () => context.push('/operators/${centre.id}'),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: insetOn(context),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              centre.name.isEmpty ? '?' : centre.name[0].toUpperCase(),
              style: TextStyle(
                fontFamily: 'Barlow Condensed',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  centre.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: inkOn(context),
                  ),
                ),
                if (centre.address != null)
                  Text(
                    centre.address!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12.5,
                      color: ink2On(context),
                    ),
                  ),
                const SizedBox(height: 4),
                AppBadge(
                  label: centre.padiStoreId != null
                      ? 'PADI'
                      : centre.ssiCenterId != null
                          ? 'SSI'
                          : centre.operatorType.label,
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
