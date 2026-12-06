import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/benthyo_icons.dart';
import '../../core/models/dive_site.dart';
import '../../core/models/enums.dart';
import '../../core/models/site_public_card.dart';
import '../../core/settings/saved_sites.dart';
import '../../core/settings/units.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/num_x.dart';
import '../../core/utils/string_x.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/spring_sheet.dart';
import '../../core/utils/country_names.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/parallax_hero_photo.dart';
import '../discovery/widgets/buddy_finder_section.dart';
import '../discovery/widgets/prep_card_section.dart';
import '../discovery/widgets/site_review_sheet.dart';
import 'dive_sites_providers.dart';
import 'map_explore_providers.dart';
import 'services/marine_currents_service.dart';
import 'widgets/site_briefing_card.dart';
import 'widgets/site_climate_card.dart';
import 'widgets/site_detail_sections.dart';
import 'widgets/site_map_panel.dart';

class DiveSiteDetailScreen extends ConsumerWidget {
  const DiveSiteDetailScreen({super.key, required this.siteId});

  final String siteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final siteAsync = ref.watch(diveSiteProvider(siteId));
    final saved = ref.watch(savedSitesProvider).contains(siteId);

    return AppScaffold(
      title: 'Dive Site',
      actions: [
        IconButton(
          tooltip: saved ? 'Remove from saved sites' : 'Save this site',
          icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
          onPressed: () => ref.read(savedSitesProvider.notifier).toggle(siteId),
        ),
      ],
      body: AsyncValueWidget(
        value: siteAsync,
        data: (site) {
          if (site == null) {
            return const Center(child: Text('Site not found'));
          }
          final scheme = Theme.of(context).colorScheme;
          final imageUrl = site.metadata['hero_image'] as String?;
          final tabBar = TabBar(
            indicatorColor: scheme.primary,
            indicatorWeight: 2,
            labelColor: scheme.surface,
            unselectedLabelColor: scheme.surface.withValues(alpha: 0.65),
            labelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
            tabs: const [
              Tab(text: 'Dives'),
              Tab(text: 'About'),
              Tab(text: 'Weather'),
              Tab(text: 'Nearby'),
            ],
          );
          return DefaultTabController(
            length: 4,
            child: NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) => [
                SliverAppBar(
                  expandedHeight: 280,
                  pinned: false,
                  automaticallyImplyLeading: false,
                  stretch: true,
                  backgroundColor: scheme.onSurface,
                  foregroundColor: scheme.surface,
                  flexibleSpace: FlexibleSpaceBar(
                    background: ParallaxHeroPhoto(
                      imageUrl: imageUrl,
                      title: site.name,
                      subtitle:
                          '${site.region ?? 'Unknown'}  •  ${countryName(site.countryCode)}',
                      tags: [
                        Chip(label: Text(site.difficulty.label)),
                        Chip(label: Text(site.siteType.label)),
                        if (site.verified)
                          Chip(
                            avatar: Icon(
                              Icons.verified_outlined,
                              color: scheme.primary,
                              size: 16,
                            ),
                            label: const Text('Verified'),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _TabBarHeader(
                    tabBar: tabBar,
                    background: scheme.onSurface,
                  ),
                ),
              ],
              body: TabBarView(
                children: [
                  _DivesTab(site: site),
                  _AboutTab(site: site),
                  _WeatherTab(site: site),
                  _NearbyTab(site: site),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Dives ──────────────────────────────────────────────────────────────────

class _DivesTab extends ConsumerWidget {
  const _DivesTab({required this.site});

  final DiveSite site;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final cardAsync = ref.watch(sitePublicCardProvider(site.id));

    return ListView(
      key: const PageStorageKey('site-dives'),
      padding: const EdgeInsets.all(AppSpacing.md).copyWith(
        bottom: BottomPadding.of(context, minimum: AppSpacing.md),
      ),
      children: [
        _ChartPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SiteStatsRow(site: site, units: units),
              const SizedBox(height: AppSpacing.lg),
              SiteDepthRuler(
                depthMin: site.depthMin,
                depthMax: site.depthMax,
                units: units,
                estimated: site.metadata['depth_estimated'] == true,
              ),
              AsyncValueWidget(
                value: cardAsync,
                data: (card) {
                  if (card == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.lg),
                    child: _CommunityStats(card: card, units: units),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        FilledButton.icon(
          onPressed: () => context.push('/dive-logs/create?siteId=${site.id}'),
          icon: const Icon(Icons.add),
          label: const Text('Log a dive here'),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          onPressed: () => context.push('/slots?siteId=${site.id}'),
          icon: const Icon(Icons.event_available_outlined),
          label: const Text('See departures here'),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          onPressed: () => context.push('/sightings/add?siteId=${site.id}'),
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('Report sighting'),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          onPressed: () => showSiteReviewSheet(context, ref, site.id),
          icon: const Icon(Icons.rate_review_outlined),
          label: const Text('Write a review'),
        ),
      ],
    );
  }
}

class _CommunityStats extends StatelessWidget {
  const _CommunityStats({required this.card, required this.units});

  final SitePublicCard card;
  final Units units;

  @override
  Widget build(BuildContext context) {
    final lastDive = card.lastDiveAt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'WHAT DIVERS FOUND HERE',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
            color: AppColors.data,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.md,
          children: [
            _Fact(card.totalDives.humanizedCount(), 'dives logged'),
            _Fact(card.totalSpecies.humanizedCount(), 'species recorded'),
            if (lastDive != null) _Fact(_shortDate(lastDive), 'last dive'),
            if (card.avgDepthM != null)
              _Fact(units.depth(card.avgDepthM!, decimals: 1), 'avg max depth'),
            if (card.avgVisibilityM != null)
              _Fact(units.depth(card.avgVisibilityM!), 'avg visibility'),
          ],
        ),
        if (card.topSpecies.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: card.topSpecies.take(4).map((sp) {
              return Chip(
                label: Text(
                  '${sp.commonName} · ${sp.sightingCount.humanizedCount()}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.chartInk,
                  ),
                ),
                visualDensity: VisualDensity.compact,
                backgroundColor: AppColors.chartInset,
                side: const BorderSide(color: AppColors.chartRule),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: AppColors.chartInk,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.7,
            color: AppColors.chartInk3,
          ),
        ),
      ],
    );
  }
}

// ── About ──────────────────────────────────────────────────────────────────

class _AboutTab extends ConsumerWidget {
  const _AboutTab({required this.site});

  final DiveSite site;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      key: const PageStorageKey('site-about'),
      padding: const EdgeInsets.all(AppSpacing.md).copyWith(
        bottom: BottomPadding.of(context, minimum: AppSpacing.md),
      ),
      children: [
        // The hero in the app bar is a Commons photo on some sites; the
        // licence needs the credit on the page, not only in the metadata.
        if ((site.metadata['hero_image_credit'] as String?)?.trim().isNotEmpty ??
            false) ...[
          Text(
            'Photo: ${site.metadata['hero_image_credit']}',
            style: textTheme.bodySmall?.copyWith(color: AppColors.chartInk3),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (site.description?.trim().isNotEmpty ?? false) ...[
          Text(
            site.description!,
            style: textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        _InfoRow(
          icon: Icons.vertical_align_bottom,
          label: '${units.depthRange(site.depthMin, site.depthMax)} depth',
        ),
        _InfoRow(
          icon: Icons.signal_cellular_alt,
          label: '${site.difficulty.label} difficulty',
        ),
        _InfoRow(
          icon: Icons.category_outlined,
          label: site.siteType.label,
        ),
        _InfoRow(
          icon: Icons.directions_boat_outlined,
          label: '${site.accessType.label} access',
        ),
        _InfoRow(
          icon: Icons.public,
          label:
              '${site.region.orPlaceholder('Unknown')} · ${countryName(site.countryCode)}',
        ),
        _InfoRow(
          icon: Icons.place_outlined,
          label: '${site.location.latitude.toStringAsFixed(3)}, '
              '${site.location.longitude.toStringAsFixed(3)}',
        ),
        if (site.verified) ...[
          const SizedBox(height: AppSpacing.sm),
          const _VerifiedNote(),
        ],
        const SizedBox(height: AppSpacing.lg),
        // Includes its own top margin, so an unfilled site leaves no gap.
        SiteClimateCard(siteId: site.id),
        const SizedBox(height: AppSpacing.lg),
        SiteMapPanel(site: site),
        const SizedBox(height: AppSpacing.lg),
        SiteBriefingCard(siteId: site.id),
        SiteChartFacts(site: site),
        const SizedBox(height: AppSpacing.lg),
        PrepCardSection(siteId: site.id, siteSlug: site.slug),
      ],
    );
  }
}

class _VerifiedNote extends StatelessWidget {
  const _VerifiedNote();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.verified_outlined, size: 16, color: scheme.primary),
        const SizedBox(width: 6),
        Text(
          'Coordinates verified by a moderator',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

// ── Weather ────────────────────────────────────────────────────────────────

class _WeatherTab extends ConsumerWidget {
  const _WeatherTab({required this.site});

  final DiveSite site;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final conditionsAsync = ref.watch(siteConditionsProvider(site.id));
    final seaAsync = ref.watch(seaConditionsProvider(site.location));
    final liveAsync = ref.watch(siteLiveCurrentProvider(site.location));
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return ListView(
      key: const PageStorageKey('site-weather'),
      padding: const EdgeInsets.all(AppSpacing.md).copyWith(
        bottom: BottomPadding.of(context, minimum: AppSpacing.md),
      ),
      children: [
        Text('Today at ${site.name}', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Live sea state and what divers logged here before.',
          style: textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.md),
        seaAsync.when(
          data: (sea) => sea.isEmpty
              ? Text(
                  'No live sea state available for this site.',
                  style: textTheme.bodySmall?.copyWith(color: muted),
                )
              : _ChartPanel(child: SiteSeaStateRow(sea: sea, units: units)),
          loading: () => const _InlineLoader(),
          error: (_, __) => Text(
            'Live sea state is unavailable right now.',
            style: textTheme.bodySmall?.copyWith(color: muted),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _ChartPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'LOGGED CONDITIONS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                  color: AppColors.data,
                ),
              ),
              AsyncValueWidget(
                value: conditionsAsync,
                loading: const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.data,
                      ),
                    ),
                  ),
                ),
                data: (conditions) => Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: SiteConditionsRow(
                    conditions: conditions,
                    units: units,
                  ),
                ),
              ),
            ],
          ),
        ),
        liveAsync.when(
          data: (MarineCurrentSample? live) {
            if (live == null) return const SizedBox.shrink();
            final hint = DriftPlanHint.compute(
              depthMin: site.depthMin,
              depthMax: site.depthMax,
              siteType: site.siteType.dbValue,
              units: units,
              liveCurrent: live,
              loggedVisibilityM: conditionsAsync.valueOrNull?.avgVisibilityM,
            );
            return Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: SiteDriftHintCard(hint: hint, live: live, units: units),
            );
          },
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _InlineLoader extends StatelessWidget {
  const _InlineLoader();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}

// ── Nearby ─────────────────────────────────────────────────────────────────

class _NearbyTab extends ConsumerWidget {
  const _NearbyTab({required this.site});

  final DiveSite site;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final nearbyAsync = ref.watch(nearbySitesProvider(site.location));
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return ListView(
      key: const PageStorageKey('site-nearby'),
      padding: const EdgeInsets.all(AppSpacing.md).copyWith(
        bottom: BottomPadding.of(context, minimum: AppSpacing.md),
      ),
      children: [
        _CentresSection(site: site),
        Text('Dive sites within 100 km', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        AsyncValueWidget(
          value: nearbyAsync,
          isEmpty: (sites) => sites.every((s) => s.id == site.id),
          empty: Text(
            'No other dive sites within 100 km.',
            style: textTheme.bodySmall?.copyWith(color: muted),
          ),
          data: (sites) {
            final others = sites.where((s) => s.id != site.id).toList();
            return Column(
              children: others.take(20).map((nearby) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: BenthyoIcon(
                    glyph: BenthyoGlyph.pin,
                    size: 22,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  title: Text(nearby.name),
                  subtitle: Text(
                    [
                      if (nearby.region != null) nearby.region!,
                      countryName(nearby.countryCode),
                      units.distanceKm(nearby.distanceM / 1000),
                    ].where((s) => s.isNotEmpty).join(' · '),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/dive-sites/${nearby.id}'),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        _WrecksNearbySection(siteId: site.id),
        BuddyFinderSection(siteId: site.id),
      ],
    );
  }
}

/// Wrecks from the chart registry near this site. They are not dive sites:
/// the list is context, marked unverified, and never navigates to a site page.
class _WrecksNearbySection extends ConsumerWidget {
  const _WrecksNearbySection({required this.siteId});

  final String siteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wrecksAsync = ref.watch(nearbyWrecksProvider(siteId));
    final units = ref.watch(unitsProvider);
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return wrecksAsync.maybeWhen(
      data: (wrecks) {
        if (wrecks.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Wrecks nearby', style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'From the wreck registry, unverified. They are charted wrecks, '
              'not dive sites.',
              style: textTheme.bodySmall?.copyWith(color: muted),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final wreck in wrecks.take(8))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.anchor),
                title: Text(wreck.name),
                subtitle: Text(
                  [
                    units.distanceKm(wreck.distanceM / 1000),
                    if (wreck.depthMax != null && wreck.depthMax! > 0)
                      units.depth(wreck.depthMax!),
                    if (wreck.source != null)
                      wreck.source == 'emodnet_wrecks'
                          ? 'EMODnet'
                          : 'Wikidata',
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.info_outline, size: 18),
                onTap: () => _showWreck(context, wreck, units),
              ),
          ],
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }

  void _showWreck(BuildContext context, NearbyWreck wreck, Units units) {
    final textTheme = Theme.of(context).textTheme;
    showSpringBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(wreck.name, style: textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.sm),
              Text(
                [
                  units.distanceKm(wreck.distanceM / 1000),
                  if (wreck.depthMax != null && wreck.depthMax! > 0)
                    units.depth(wreck.depthMax!),
                  if (wreck.countryCode != null)
                    countryName(wreck.countryCode),
                ].join(' · '),
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'This is a charted wreck from the public registry, not a '
                'Benthyo dive site. Depth and position are the registry\'s; '
                'nothing here has been dived or verified by us.',
                style: textTheme.bodySmall?.copyWith(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The centres that run this site. Most sites have none linked, so the whole
/// section disappears rather than showing an empty heading.
class _CentresSection extends ConsumerWidget {
  const _CentresSection({required this.site});

  final DiveSite site;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final centres = ref.watch(siteOperatorsProvider(site.id)).valueOrNull ??
        const <SiteOperator>[];
    if (centres.isEmpty) return const SizedBox.shrink();

    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Centres that dive here', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        for (final centre in centres)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.scuba_diving_outlined),
            title: Text(centre.name),
            subtitle: centre.type.isEmpty ? null : Text(centre.type),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/operators/${centre.id}'),
          ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}

// ── Shared bits ────────────────────────────────────────────────────────────

/// Pins the tab bar under the hero so it never overlaps the site's subtitle.
class _TabBarHeader extends SliverPersistentHeaderDelegate {
  _TabBarHeader({required this.tabBar, required this.background});

  final TabBar tabBar;
  final Color background;

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return ColoredBox(color: background, child: tabBar);
  }

  @override
  bool shouldRebuild(covariant _TabBarHeader oldDelegate) =>
      oldDelegate.tabBar != tabBar || oldDelegate.background != background;
}

/// The chart is always the deep layer, so soundings and weather sit on a dark
/// panel even on the salt-coloured detail page.
class _ChartPanel extends StatelessWidget {
  const _ChartPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.chartInset,
        border: Border.all(color: AppColors.chartRule),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: child,
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

String _shortDate(DateTime value) {
  final local = value.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[local.month - 1]} ${local.day}, ${local.year}';
}
