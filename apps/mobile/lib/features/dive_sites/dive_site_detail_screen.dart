import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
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
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/spring_sheet.dart';
import '../../core/utils/country_names.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/parallax_hero_photo.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/ui_kit.dart';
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
    // Hero cascade: catalogue photo → sighting photo → species seen here →
    // satellite. While it resolves, the catalogue photo (if any) shows.
    final heroAsync = ref.watch(siteHeroProvider(siteId));
    // Same provider the Overview tab already watches (cached, no new query):
    // only the count, for the verified badge under the title.
    final verifiedSightings = ref.watch(
      sitePublicCardProvider(siteId)
          .select((card) => card.valueOrNull?.verifiedSightings),
    );
    final saved = ref.watch(savedSitesProvider).contains(siteId);

    return AppScaffold(
      body: AsyncValueWidget(
        value: siteAsync,
        loading: const _SiteDetailSkeleton(),
        onRetry: () => ref.invalidate(diveSiteProvider(siteId)),
        data: (site) {
          if (site == null) {
            return EmptyState(
              icon: Icons.place_outlined,
              title: 'Site not found',
              subtitle: 'This site may have been removed.',
              actionLabel: 'Go back',
              onAction: () => context.canPop() ? context.pop() : null,
            );
          }
          final imageUrl = heroAsync.valueOrNull?.url ??
              site.metadata['hero_image'] as String?;
          // Same caption the About tab renders, put where the image is:
          // licence credit stays visible on the hero (03 §4), not only
          // after switching tabs. Null (no resolved credit yet) shows
          // nothing, exactly as About behaves.
          final metaCredit =
              (site.metadata['hero_image_credit'] as String?)?.trim();
          final heroCaption = heroAsync.valueOrNull?.caption ??
              (metaCredit == null || metaCredit.isEmpty
                  ? null
                  : 'Photo: $metaCredit');
          // Airbnb category tabs (REDESIGN/04): 2px underline on a hairline
          // rule instead of the filled pill; the tab controller and its
          // navigation are unchanged.
          final tabBar = TabBar(
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: UnderlineTabIndicator(
              borderSide: BorderSide(width: 2, color: inkOn(context)),
              insets: const EdgeInsets.symmetric(horizontal: 12),
            ),
            labelColor: inkOn(context),
            unselectedLabelColor: ink3On(context),
            labelStyle: Theme.of(context).textTheme.bodyMedium!.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
            unselectedLabelStyle:
                Theme.of(context).textTheme.bodyMedium!.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
            tabs: const [
              Tab(text: 'Overview'),
              Tab(text: 'About'),
              Tab(text: 'Weather'),
              Tab(text: 'Nearby'),
            ],
          );
          return DefaultTabController(
            length: 4,
            child: Stack(
              children: [
                NestedScrollView(
                  headerSliverBuilder: (context, innerBoxIsScrolled) => [
                    SliverAppBar(
                      expandedHeight: 320,
                      pinned: false,
                      automaticallyImplyLeading: false,
                      stretch: true,
                      backgroundColor: AppColors.navy,
                      systemOverlayStyle: SystemUiOverlayStyle.light,
                      flexibleSpace: FlexibleSpaceBar(
                        collapseMode: CollapseMode.parallax,
                        background: Stack(
                          fit: StackFit.expand,
                          children: [
                            // Photo only: the title sits sober below the
                            // hero (next sliver), not overlaid at 40px.
                            ParallaxHeroPhoto(
                              imageUrl: imageUrl,
                              // SiteHero exposes one resolved photo today, so
                              // this stays the single-photo hero (no dots);
                              // the carousel lights up if the cascade ever
                              // hands the detail more than one real URL.
                              imageUrls: [
                                if (imageUrl != null) imageUrl,
                              ],
                              title: '',
                            ),
                            if (heroCaption != null)
                              Positioned(
                                left: AppSpacing.md,
                                right: AppSpacing.md,
                                bottom: 12,
                                child: Text(
                                  heroCaption,
                                  textAlign: TextAlign.right,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall!
                                      .copyWith(
                                        fontSize: 11,
                                        color: Colors.white
                                            .withValues(alpha: 0.88),
                                      ),
                                ),
                              ),
                            Positioned(
                              left: AppSpacing.md,
                              right: AppSpacing.md,
                              top: MediaQuery.paddingOf(context).top + 6,
                              child: Row(
                                children: [
                                  AppIconButton.back(context,
                                      dark: true,
                                      onTap: () => context.pop(),
                                    ),
                                  const Spacer(),
                                  AppIconButton(
                                    icon: saved
                                        ? Icons.bookmark
                                        : Icons.bookmark_border,
                                    tooltip: saved
                                        ? 'Remove from saved sites'
                                        : 'Save this site',
                                    dark: true,
                                    onTap: () => ref
                                        .read(savedSitesProvider.notifier)
                                        .toggle(siteId),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Sober title block under the photo (03 §2 display
                    // 22/600, §4 meta below the photo). Same strings the
                    // hero overlay used to carry.
                    SliverToBoxAdapter(
                      child: Container(
                        color: groundOn(context),
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.md,
                          AppSpacing.md,
                          AppSpacing.xs,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              site.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .displayMedium!
                                  .copyWith(color: inkOn(context)),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${site.region ?? 'Unknown'} · '
                              '${countryName(site.countryCode)}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium!
                                  .copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: ink3On(context),
                                  ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                AppBadge(
                                  label: site.difficulty.label,
                                  tone: BadgeTone.warn,
                                ),
                                AppBadge(
                                  label: '${site.siteType.label} · '
                                      '${site.accessType.label}',
                                ),
                                // Guest-favorite analogue, data-gated
                                // (REDESIGN/04 §3): moderator-verified site
                                // with >=10 verified sightings. Below the
                                // photo, never over it (03 §4).
                                if (site.verified &&
                                    (verifiedSightings ?? 0) >= 10)
                                  AppBadge(
                                    label: '${verifiedSightings!.humanizedCount()} '
                                        'verified sightings',
                                    tone: BadgeTone.ok,
                                    icon: Icons.verified_outlined,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _TabBarHeader(
                        tabBar: tabBar,
                        background: groundOn(context),
                      ),
                    ),
                  ],
                  body: TabBarView(
                    children: [
                      _OverviewTab(site: site),
                      _AboutTab(
                        site: site,
                        caption: heroAsync.valueOrNull?.caption,
                      ),
                      _WeatherTab(site: site),
                      _NearbyTab(site: site),
                    ],
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _SiteActionBar(siteId: site.id),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The fixed bar: the one action this page exists for, plus a photo shortcut.
class _SiteActionBar extends StatelessWidget {
  const _SiteActionBar({required this.siteId});

  final String siteId;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: groundOn(context).withValues(alpha: 0.97),
        // Floating surface (03 §3): hairline top edge plus the mirrored
        // 3-layer shadow. No price line: sites carry no price field.
        border: Border(top: BorderSide(color: ruleOn(context))),
        boxShadow: [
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
        minimum: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: [
            Expanded(
              child: AppCta(
                label: 'Log a dive here',
                icon: Icons.add,
                onTap: () => context.push('/dive-logs/create?siteId=$siteId'),
              ),
            ),
            const SizedBox(width: 10),
            AppIconButton(
              icon: Icons.add_a_photo_outlined,
              tooltip: 'Report a sighting',
              size: 54,
              onTap: () => context.push('/sightings/add?siteId=$siteId'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Overview ───────────────────────────────────────────────────────────────

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({required this.site});

  final DiveSite site;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final cardAsync = ref.watch(sitePublicCardProvider(site.id));
    final seaAsync = ref.watch(seaConditionsProvider(site.location));

    return ListView(
      key: const PageStorageKey('site-overview'),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        BottomPadding.of(context, minimum: 104),
      ),
      children: [
        _DepthCard(site: site, units: units),
        const SizedBox(height: AppSpacing.sm),
        seaAsync.maybeWhen(
          data: (sea) => sea.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _SiteCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _CardHead(
                          label: 'CONDITIONS',
                          trailing: 'Open-Meteo model',
                        ),
                        const SizedBox(height: 10),
                        SiteSeaStateRow(sea: sea, units: units),
                      ],
                    ),
                  ),
                ),
          orElse: () => const SizedBox.shrink(),
        ),
        SiteClimateCard(siteId: site.id),
        const SizedBox(height: AppSpacing.sm),
        AsyncValueWidget(
          value: cardAsync,
          onRetry: () => ref.invalidate(sitePublicCardProvider(site.id)),
          data: (card) {
            if (card == null) return const SizedBox.shrink();
            return _SiteCard(child: _CommunityStats(card: card, units: units));
          },
        ),
      ],
    );
  }
}

class _DepthCard extends StatelessWidget {
  const _DepthCard({required this.site, required this.units});

  final DiveSite site;
  final Units units;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final estimated = site.metadata['depth_estimated'] == true;
    final approxCoords = site.metadata['coords_precision'] != 'geocoded';

    return _SiteCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DepthColumn(depthMax: site.depthMax),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '${estimated ? '~' : ''}${units.depth(site.depthMax)}',
                              style: text.displayLarge?.copyWith(
                                color: inkOn(context),
                              ),
                            ),
                          ),
                          Text(
                            estimated ? 'Max depth (est.)' : 'Max depth',
                            style: text.bodySmall
                                ?.copyWith(color: ink2On(context)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          site.difficulty.label,
                          style: text.displayMedium?.copyWith(
                            fontSize: 22,
                            color: inkOn(context),
                          ),
                        ),
                        Text(
                          'Level',
                          style:
                              text.bodySmall?.copyWith(color: ink2On(context)),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${units.depthRange(site.depthMin, site.depthMax)} · '
                  '${site.accessType.label} access',
                  style: text.bodySmall?.copyWith(
                    color: ink2On(context),
                    height: 1.4,
                  ),
                ),
                if (approxCoords) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.mint,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.lock_outline,
                          size: 11,
                          color: AppColors.mintInk,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Coordinates approximate',
                            style: text.labelSmall?.copyWith(
                              color: AppColors.mintInk,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The mockup's vertical water column: surface at the top, marker at the
/// site's max depth.
class _DepthColumn extends StatelessWidget {
  const _DepthColumn({required this.depthMax});

  final double depthMax;

  @override
  Widget build(BuildContext context) {
    // 60 m column, same scale as the horizontal ruler.
    final t = (depthMax / 60).clamp(0.0, 1.0);
    return SizedBox(
      width: 34,
      height: 110,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF8FDCD6), AppColors.deep, AppColors.abyss],
                ),
                borderRadius: BorderRadius.circular(17),
              ),
            ),
          ),
          Align(
            alignment: Alignment(0, -1 + 2 * t),
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: AppColors.signal, width: 3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One light surface for every block on the page, so the site reads as a
/// stack of cards rather than a page of loose text.
class _SiteCard extends StatelessWidget {
  const _SiteCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      radius: AppRadius.lg,
      child: child,
    );
  }
}

class _CardHead extends StatelessWidget {
  const _CardHead({required this.label, this.trailing});

  final String label;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              letterSpacing: 1.1,
            ),
          ),
        ),
        if (trailing != null)
          Text(
            trailing!,
            style: text.bodySmall?.copyWith(color: ink3On(context)),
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
        const _CardHead(label: 'WHAT DIVERS FOUND HERE'),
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
          Text(
            'Seen here',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: ink3On(context),
                  letterSpacing: 0.8,
                ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: card.topSpecies.take(4).map((sp) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
                child: Text(
                  '${sp.commonName} · ${sp.sightingCount.humanizedCount()}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: AppColors.mintInk,
                        fontWeight: FontWeight.w500,
                      ),
                ),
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
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: text.displayMedium?.copyWith(
            fontSize: 24,
            height: 1.1,
            color: inkOn(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label.toUpperCase(),
          style: text.labelSmall?.copyWith(
            color: ink3On(context),
            letterSpacing: 0.7,
          ),
        ),
      ],
    );
  }
}

// ── About ──────────────────────────────────────────────────────────────────

class _AboutTab extends ConsumerWidget {
  const _AboutTab({required this.site, this.caption});

  final DiveSite site;

  /// Ready-to-render hero caption from the cascade (licence credit, "Seen
  /// here: …" or the satellite attribution). Null keeps the old behaviour:
  /// the catalogue credit straight from metadata.
  final String? caption;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsProvider);
    final textTheme = Theme.of(context).textTheme;
    final metaCredit = (site.metadata['hero_image_credit'] as String?)?.trim();
    final heroCaption = caption ??
        (metaCredit == null || metaCredit.isEmpty
            ? null
            : 'Photo: $metaCredit');

    return ListView(
      key: const PageStorageKey('site-about'),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        BottomPadding.of(context, minimum: 104),
      ),
      children: [
        // The hero is a Commons photo on some sites, a sighting or species
        // photo on others, a satellite view on the rest; the caption says
        // which, and the licence needs the credit on the page either way.
        if (heroCaption != null) ...[
          Text(
            heroCaption,
            style: textTheme.bodySmall?.copyWith(color: ink3On(context)),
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
        SiteMapPanel(site: site),
        const SizedBox(height: AppSpacing.lg),
        SiteBriefingCard(siteId: site.id),
        SiteChartFacts(site: site),
        const SizedBox(height: AppSpacing.lg),
        PrepCardSection(siteId: site.id, siteSlug: site.slug),
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          onPressed: () => context.push('/slots?siteId=${site.id}'),
          icon: const Icon(Icons.event_available_outlined),
          label: const Text('See departures here'),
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
    final liveAsync = ref.watch(siteLiveCurrentProvider(site.location));
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return ListView(
      key: const PageStorageKey('site-weather'),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        BottomPadding.of(context, minimum: 104),
      ),
      children: [
        Text(
          'What divers logged at ${site.name}',
          style: textTheme.titleMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Conditions recorded by divers who dived here, not a forecast.',
          style: textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.md),
        _SiteCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _CardHead(label: 'LOGGED CONDITIONS'),
              AsyncValueWidget(
                value: conditionsAsync,
                onRetry: () => ref.invalidate(siteConditionsProvider(site.id)),
                loading: const _ConditionsSkeleton(),
                data: (conditions) => Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: SiteConditionsRow(
                    conditions: conditions,
                    units: units,
                    showRules: false,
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
          loading: () => const Padding(
            padding: EdgeInsets.only(top: AppSpacing.md),
            child: _SkeletonLine(),
          ),
          error: (_, __) => Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Text(
              'Live current unavailable.',
              style: textTheme.bodySmall?.copyWith(color: muted),
            ),
          ),
        ),
      ],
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
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        BottomPadding.of(context, minimum: 104),
      ),
      children: [
        _CentresSection(site: site),
        Text('Dive sites within 100 km', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        AsyncValueWidget(
          value: nearbyAsync,
          onRetry: () => ref.invalidate(nearbySitesProvider(site.location)),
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
                      wreck.source == 'emodnet_wrecks' ? 'EMODnet' : 'Wikidata',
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
                  if (wreck.countryCode != null) countryName(wreck.countryCode),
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

/// Pins the tab bar under the title block so it never overlaps content.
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
    // Underline tabs on a hairline rule (REDESIGN/04): no pill shell, no
    // shadow — the 2px indicator sits flush above the rule.
    return ColoredBox(
      color: background,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: ruleOn(context))),
          ),
          child: tabBar,
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _TabBarHeader oldDelegate) =>
      oldDelegate.tabBar != tabBar || oldDelegate.background != background;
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

/// Typed placeholder for the whole page while the site row loads: hero
/// block at its real 320 height, title/meta lines, badge row, tab labels.
/// Dummy strings are paint only; semantics are excluded.
class _SiteDetailSkeleton extends StatelessWidget {
  const _SiteDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ExcludeSemantics(
      child: AppSkeleton(
        enabled: true,
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            Container(height: 320, color: AppColors.navy),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Site name',
                    maxLines: 1,
                    style: textTheme.displayMedium!.copyWith(
                      color: inkOn(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Region · Country',
                    maxLines: 1,
                    style: textTheme.bodyMedium!.copyWith(
                      fontSize: 14,
                      color: ink3On(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Container(
                        width: 96,
                        height: 24,
                        decoration: BoxDecoration(
                          color: insetOn(context),
                          borderRadius:
                              BorderRadius.circular(AppRadius.full),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 120,
                        height: 24,
                        decoration: BoxDecoration(
                          color: insetOn(context),
                          borderRadius:
                              BorderRadius.circular(AppRadius.full),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  for (final label in const [
                    'Overview',
                    'About',
                    'Weather',
                    'Nearby',
                  ])
                    Text(
                      label,
                      style: textTheme.bodyMedium!.copyWith(
                        fontSize: 14,
                        color: inkOn(context),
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

/// Loading shape for the logged-conditions row: two chip slots, the same
/// pair the loaded row renders side by side.
class _ConditionsSkeleton extends StatelessWidget {
  const _ConditionsSkeleton();

  @override
  Widget build(BuildContext context) {
    return const ExcludeSemantics(
      child: AppSkeleton(
        enabled: true,
        child: Row(
          children: [
            Expanded(child: SkeletonBox(width: 110, height: 16)),
            SizedBox(width: 12),
            Expanded(child: SkeletonBox(width: 110, height: 16)),
          ],
        ),
      ),
    );
  }
}

class _SkeletonLine extends StatelessWidget {
  const _SkeletonLine();

  @override
  Widget build(BuildContext context) {
    return const ExcludeSemantics(
      child: AppSkeleton(
        enabled: true,
        child: SkeletonBox(width: 170, height: 14),
      ),
    );
  }
}

