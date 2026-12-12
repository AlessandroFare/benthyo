import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/dive_site.dart';
import '../../../core/models/enums.dart';
import '../../../core/settings/units.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/country_names.dart';
import '../../../core/widgets/app_network_image.dart';
import '../../../core/widgets/async_value_widget.dart';
import '../../../core/widgets/bottom_padding.dart';
import '../../../core/widgets/shimmer_skeleton.dart';
import '../../../core/widgets/ui_kit.dart';
import '../dive_sites_providers.dart';
import '../map_explore_providers.dart';
import '../services/marine_currents_service.dart';
import 'site_climate_card.dart';
import 'site_detail_sections.dart';

class SitePreviewSheet extends ConsumerWidget {
  const SitePreviewSheet({
    super.key,
    required this.site,
    required this.onClose,
    this.distanceKm,
    this.docked = false,
  });

  final DiveSite site;
  final double? distanceKm;
  final VoidCallback onClose;

  /// On the inner display the preview becomes the right page of the spread:
  /// a full-height panel beside the chart, not a sheet over it.
  final bool docked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conditionsAsync = ref.watch(siteConditionsProvider(site.id));
    // Same hero cascade as the detail page: catalogue photo now, richer
    // layers (sighting/species/satellite) as they resolve.
    final heroAsync = ref.watch(siteHeroProvider(site.id));
    final heroUrl = heroAsync.valueOrNull?.url ?? site.heroImageUrl;
    final liveCurrentAsync = ref.watch(siteLiveCurrentProvider(site.location));
    final seaAsync = ref.watch(seaConditionsProvider(site.location));
    final units = ref.watch(unitsProvider);

    // The preview lives on the chart, which is dark in every app theme, but
    // its inner widgets read Theme.of(context): in light mode they painted
    // dark ink on the dark panel. Force the dark scheme for the subtree.
    return Theme(
      data: AppTheme.darkTheme,
      child: Container(
        constraints: docked
            ? const BoxConstraints()
            : BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.76,
              ),
        decoration: BoxDecoration(
          color: AppColors.chartPanel,
          borderRadius: docked
              ? const BorderRadius.horizontal(
                  left: Radius.circular(AppRadius.xl),
                )
              : const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.xl),
                ),
          border: Border(
            left: docked
                ? const BorderSide(color: Color(0x2E67E0D2))
                : BorderSide.none,
            top: docked
                ? BorderSide.none
                : const BorderSide(color: Color(0x2E67E0D2)),
          ),
          // The one floating shadow (03 §3), ink-tinted and mirrored
          // toward the chart the panel floats over.
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.02),
              blurRadius: 0,
              spreadRadius: 1,
            ),
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: docked ? const Offset(-2, 0) : const Offset(0, -2),
            ),
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.10),
              blurRadius: 8,
              offset: docked ? const Offset(-4, 0) : const Offset(0, -4),
            ),
          ],
        ),
      child: SafeArea(
        // The docked panel is a page beside the system column: its top needs
        // the status inset, but the column inset is already handled by the map
        // placing the panel left of the rail. Bottom stays on in sheet mode:
        // the map Scaffold extends its body under the floating tab bar, so
        // padding.bottom carries the bar footprint and BottomPadding.of
        // (scroll padding below) lifts the actions clear of it. In docked
        // mode the panel sits beside the rail — no bar underneath.
        top: docked,
        bottom: !docked,
        left: !docked,
        right: !docked,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            docked ? AppSpacing.lg : AppSpacing.xs,
            AppSpacing.lg,
            AppSpacing.lg,
          ).copyWith(
            bottom: BottomPadding.of(context, minimum: AppSpacing.lg),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag handle: tap or swipe down to dismiss.
              if (!docked)
                Center(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onClose,
                    onVerticalDragEnd: (details) {
                      if ((details.primaryVelocity ?? 0) > 250) onClose();
                    },
                    child: SizedBox(
                      width: 96,
                      height: 48,
                      child: Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.chartRule,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.xs),

              if (heroUrl != null) ...[
                // AppNetworkImage has no semanticLabel parameter (04 §3):
                // label the photo at the Semantics layer instead.
                Semantics(
                  image: true,
                  label: 'Photo of ${site.name}',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    child: AppNetworkImage(
                      heroUrl,
                      width: double.infinity,
                      height: 150,
                      fit: BoxFit.cover,
                      cacheWidth: 800,
                      webHtmlElementStrategy:
                          WebHtmlElementStrategy.fallback,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                if (heroAsync.valueOrNull?.caption != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    heroAsync.valueOrNull!.caption!,
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                          fontSize: 11,
                          color: AppColors.chartInk2,
                        ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
              ],

              // Eyebrow + close
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        [
                          'DIVE SITE',
                          (site.region ?? countryName(site.countryCode))
                              .toUpperCase(),
                        ].join(' · '),
                        style:
                            Theme.of(context).textTheme.labelMedium!.copyWith(
                                  fontSize: 11,
                                  letterSpacing: 1.4,
                                  color: AppColors.data,
                                ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: onClose,
                    visualDensity: VisualDensity.compact,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    tooltip: 'Close',
                    icon: const Icon(
                      Icons.close,
                      size: 20,
                      color: AppColors.chartInk2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxs),

              // Name
              Text(
                site.name,
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      color: AppColors.chartInk,
                    ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),

              // Meta
              Text(
                [
                  if (distanceKm != null)
                    '${units.distanceKm(distanceKm!)} away',
                  site.siteType.label,
                  site.accessType.label,
                  if (site.verified == true) 'Verified',
                ].join(' · '),
                // Technical numbers wear mono (03 §2): distance, type and
                // access read as one instrument line, not prose.
                style: TextStyle(
                  fontFamily: monoFont,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.chartInk2,
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Soundings
              SiteStatsRow(site: site, units: units),
              const SizedBox(height: AppSpacing.md),

              // ── Depth profile ──────────────────────────────────────────
              SiteDepthRuler(
                depthMin: site.depthMin,
                depthMax: site.depthMax,
                units: units,
                estimated: site.metadata['depth_estimated'] == true,
              ),
              const SizedBox(height: AppSpacing.md),

              // ── ETL chart metadata ─────────────────────────────────────
              SiteChartFacts(site: site),

              // ── Conditions chips ───────────────────────────────────────
              AsyncValueWidget(
                value: conditionsAsync,
                onRetry: () => ref.invalidate(siteConditionsProvider(site.id)),
                loading: const _ConditionsSkeleton(),
                data: (conditions) =>
                    SiteConditionsRow(conditions: conditions, units: units),
              ),

              // ── Seasonal sea temperature (climatology, a model) ────────
              SiteClimateCard(siteId: site.id),
              const SizedBox(height: AppSpacing.sm),

              // ── Today's sea state (free model, no key) ─────────────────
              seaAsync.when(
                data: (sea) => sea.isEmpty
                    ? const SizedBox.shrink()
                    : SiteSeaStateRow(sea: sea, units: units),
                loading: () => const _PreviewSkeletonLine(),
                error: (_, __) => const _UnavailableLine(
                  text: 'Sea conditions unavailable.',
                ),
              ),

              // ── Live current / drift hint ──────────────────────────────
              liveCurrentAsync.when(
                data: (MarineCurrentSample? live) {
                  if (live == null) return const SizedBox.shrink();
                  final hint = DriftPlanHint.compute(
                    depthMin: site.depthMin,
                    depthMax: site.depthMax,
                    siteType: site.siteType.dbValue,
                    units: units,
                    liveCurrent: live,
                    loggedVisibilityM:
                        conditionsAsync.valueOrNull?.avgVisibilityM,
                  );
                  return SiteDriftHintCard(hint: hint, live: live, units: units);
                },
                loading: () => const _PreviewSkeletonLine(),
                error: (_, __) => const _UnavailableLine(
                  text: 'Live current unavailable.',
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // ── Action buttons ─────────────────────────────────────────
              // One coral action, one quiet secondary. Close lives in the
              // handle and the X so the row stays a decision, not a menu.
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: _SheetButton(
                      label: 'Log a dive',
                      icon: Icons.add,
                      filled: true,
                      onTap: () {
                        onClose();
                        context.push('/dive-logs/create?siteId=${site.id}');
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    flex: 2,
                    child: _SheetButton(
                      label: 'Site',
                      onTap: () {
                        onClose();
                        context.push('/dive-sites/${site.id}');
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

// ── Inline widgets ──────────────────────────────────────────────────────────────

class _SheetButton extends StatelessWidget {
  const _SheetButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.filled = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final foreground = filled ? AppColors.onCoral : AppColors.chartInk;
    final textStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
          fontSize: 15,
          color: foreground,
        );

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: foreground),
          const SizedBox(width: 4),
        ],
        Text(label, style: textStyle),
      ],
    );

    if (filled) {
      return FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          backgroundColor: AppColors.signal,
          foregroundColor: AppColors.onCoral,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          textStyle: textStyle,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
        ),
        child: content,
      );
    }

    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: AppColors.chartInk,
        // Measured interactive border on dark (3.06 PASS on raised);
        // chartRule is decorative only (03 §1/§3).
        side: const BorderSide(color: AppColors.outlineInteractiveDark),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        textStyle: textStyle,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),
      child: content,
    );
  }
}

/// Loading shape for the conditions row: two chip slots over the same
/// ruled padding the loaded row carries (vertical 12 + 28dp row).
class _ConditionsSkeleton extends StatelessWidget {
  const _ConditionsSkeleton();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AppSkeleton(
        enabled: true,
        child: Container(
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(color: AppColors.chartRule),
              bottom: BorderSide(color: AppColors.chartRule),
            ),
          ),
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: const Row(
            children: [
              Expanded(child: SkeletonBox(width: 110, height: 16)),
              SizedBox(width: 12),
              Expanded(child: SkeletonBox(width: 110, height: 16)),
            ],
          ),
        ),
      ),
    );
  }
}

/// One reserved line while a secondary model resolves, so its card does
/// not pop the layout in when it lands.
class _PreviewSkeletonLine extends StatelessWidget {
  const _PreviewSkeletonLine();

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

/// A quiet word where a secondary section failed: it never reads as an
/// empty field, and it never pretends the section is not there.
class _UnavailableLine extends StatelessWidget {
  const _UnavailableLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall!.copyWith(
              color: AppColors.chartInk3,
            ),
      ),
    );
  }
}

