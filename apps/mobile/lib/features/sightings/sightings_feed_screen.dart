import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/mascot/benthyo_mascot.dart';
import '../../core/models/enums.dart';
import '../../core/models/sighting.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/navigation/tab_scroll_registry.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/paging.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/ui_kit.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/main_navigation.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/species_thumb.dart';
import '../dive_sites/widgets/species_picker_sheet.dart';
import 'sightings_providers.dart';
import 'suggest_correction_sheet.dart';

/// Sightings feed as a ruled chart list: photo stamps, species names in
/// the theme display role, a tonal confidence stamp.
class SightingsFeedScreen extends ConsumerStatefulWidget {
  const SightingsFeedScreen({super.key, this.embedded = false});

  /// Rendered inside the "Sea life" tab, which supplies its own app bar and
  /// navigation. Standalone, it keeps the bottom bar for deep links.
  final bool embedded;

  @override
  ConsumerState<SightingsFeedScreen> createState() =>
      _SightingsFeedScreenState();
}

class _SightingsFeedScreenState extends ConsumerState<SightingsFeedScreen> {
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _query = '';

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // Wait for a pause before querying: a search is three round-trips.
  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    final trimmed = value.trim();
    _searchDebounce = Timer(
      const Duration(milliseconds: 300),
      () => setState(() => _query = trimmed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final searching = _query.isNotEmpty;
    final feedAsync = searching
        ? ref.watch(sightingsSearchProvider(_query))
        : ref.watch(sightingsFeedProvider);
    final total = ref.watch(sightingsTotalProvider).valueOrNull;
    final searchCount = searching
        ? ref.watch(sightingsSearchCountProvider(_query)).valueOrNull
        : null;
    final currentUser = ref.watch(currentUserProvider);
    final scheme = Theme.of(context).colorScheme;

    final body = Column(
      children: [
        _SightingsHeader(
          label: searching ? 'SEARCH' : 'WORLDWIDE',
          count: searching
              ? (searchCount ?? feedAsync.valueOrNull?.length)
              : total,
          caption: searching ? 'sightings found' : null,
          capped: searching &&
              searchCount == null &&
              (feedAsync.valueOrNull?.length ?? 0) >= sightingsPageSize,
          onReport: () => context.push('/sightings/add'),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              // A true label, not a hint: never floats, so the field keeps
              // its single-line shape (same pattern as the map search).
              labelText: 'Search species or site',
              floatingLabelBehavior: FloatingLabelBehavior.never,
              labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: ink3On(context),
                    fontSize: 15,
                  ),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: searching
                  ? IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchDebounce?.cancel();
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
            ),
            onChanged: _onSearchChanged,
          ),
        ),
        Expanded(
          child: AsyncValueWidget(
            value: feedAsync,
            onRetry: () => searching
                ? ref.invalidate(sightingsSearchProvider(_query))
                : ref.invalidate(sightingsFeedProvider),
            // Typed like _SightingCardContent: 56dp thumb + title/meta lines
            // in the card padding, not a bare 120dp block.
            loading: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              itemCount: 4,
              itemBuilder: (_, __) => const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: ExcludeSemantics(
                  child: AppSkeleton(
                    enabled: true,
                    child: _FeedCardSkeleton(),
                  ),
                ),
              ),
            ),
            isEmpty: (items) => items.isEmpty,
            empty: searching
                ? EmptyState(
                    icon: Icons.search_off,
                    title: 'No sightings match "$_query"',
                    subtitle: 'Try a species name, or the site you dived.',
                    actionLabel: 'Clear search',
                    onAction: () {
                      _searchDebounce?.cancel();
                      _searchController.clear();
                      setState(() => _query = '');
                    },
                  )
                : EmptyState(
                    mascot: MascotMood.hello,
                    title: 'No sightings logged',
                    subtitle:
                        'The record is empty.\nLog the first underwater observation.',
                    actionLabel: 'Report a sighting',
                    onAction: () => context.push('/sightings/add'),
                  ),
            data: (items) {
              final lines = _linesByDay(items);
              return RefreshIndicator(
                onRefresh: () async {
                  await HapticFeedback.selectionClick();
                  if (searching) {
                    ref.invalidate(sightingsSearchProvider(_query));
                    return;
                  }
                  ref.read(sightingsFeedPagesProvider.notifier).state = 1;
                  ref.invalidate(sightingsFeedProvider);
                  ref.invalidate(sightingsTotalProvider);
                },
                color: scheme.onSurface,
                child: NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    // A search is one query, not a paged feed.
                    if (searching) return false;
                    // Load the next page of 50 as the end comes into view. The
                    // feed used to stop at the first page; a diver who scrolls
                    // now sees the whole table, a page at a time.
                    final pages = ref.read(sightingsFeedPagesProvider);
                    if (!feedAsync.isLoading &&
                        shouldLoadNextPage(
                          loaded: items.length,
                          pages: pages,
                          pageSize: sightingsPageSize,
                          extentAfter: notification.metrics.extentAfter,
                          maxPages: 40,
                        )) {
                      ref.read(sightingsFeedPagesProvider.notifier).state =
                          pages + 1;
                    }
                    return false;
                  },
                  child: ListView.builder(
                    controller: TabScrollRegistry.controllerFor('/species'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      // Clears the floating tab bar when embedded in Sea life.
                      widget.embedded ? 104 : AppSpacing.xl * 2,
                    ),
                    itemCount: lines.length,
                    itemBuilder: (context, index) {
                      final line = lines[index];
                      return switch (line) {
                        _DayLine() => _DayHeader(day: line.day),
                        _SightingLine() => _AnimatedSightingCard(
                            index: line.position,
                            child: line.sighting.isRemoved
                                ? const _RemovedSightingCard()
                                : _SightingCardContent(
                                    id: line.sighting.id,
                                    speciesId: line.sighting.speciesId,
                                    // The sighting's own photo first (the
                                    // moment that was logged), then the
                                    // species display image.
                                    imageUrl:
                                        line.sighting.photoUrls.firstOrNull ??
                                            line.sighting.speciesImageUrl,
                                    title: line.sighting.speciesName ??
                                        line.sighting.speciesScientificName ??
                                        'Unknown',
                                    site: line.sighting.siteName,
                                    count: line.sighting.count,
                                    // Bulk imports carry a default `likely`
                                    // on every row; a stamp that never changes
                                    // is noise. Human records keep it.
                                    confidence: line.sighting.source ==
                                                SightingSource.user ||
                                            line.sighting.source ==
                                                SightingSource.manual
                                        ? line.sighting.confidenceLevel
                                        : null,
                                    onTap: () => context.push(
                                      '/species/${line.sighting.speciesId}',
                                    ),
                                    onLongPress: currentUser != null &&
                                            line.sighting.userId !=
                                                currentUser.id
                                        ? () async {
                                            final species =
                                                await SpeciesPickerSheet.pick(
                                              context,
                                            );
                                            if (species != null &&
                                                context.mounted) {
                                              await showSuggestCorrectionSheet(
                                                context,
                                                ref,
                                                sightingId: line.sighting.id,
                                                proposedSpeciesId: species.id,
                                              );
                                            }
                                          }
                                        : null,
                                  ),
                          ),
                      };
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );

    if (widget.embedded) return body;

    return AppScaffold(
      title: 'Sightings',
      showBack: false,
      bottomNavigationBar: const MainNavigationBar(currentRoute: '/species'),
      body: body,
    );
  }
}

class _SightingsHeader extends StatelessWidget {
  const _SightingsHeader({
    required this.label,
    required this.count,
    required this.onReport,
    this.capped = false,
    this.caption,
  });

  final String label;
  final int? count;
  final VoidCallback onReport;

  /// Overrides the line under the number ("sightings found" for a search).
  final String? caption;

  /// The search returned at most one page and the real total is unknown: a
  /// count at the cap is "50+", not the real total, so it must not read as one.
  final bool capped;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Kicker(label, color: ink2On(context)),
                const SizedBox(height: 6),
                Text(
                  count == null
                      ? 'Sightings'
                      : '${NumberFormat.decimalPattern().format(count)}'
                          '${capped ? '+' : ''}',
                  style: TextStyle(
                    fontSize: count == null ? 34 : 46,
                    fontWeight: FontWeight.w700,
                    height: 0.95,
                    color: inkOn(context),
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(height: 4),
                  Kicker(
                    caption ??
                        (capped ? 'sightings shown' : 'sightings reported'),
                    color: ink2On(context),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Semantics(
            button: true,
            label: 'Report a sighting',
            excludeSemantics: true,
            onTap: onReport,
            child: AppChip(
              label: 'Report',
              selected: true,
              coral: true,
              height: 40,
              leading: const Icon(
                Icons.add_a_photo_outlined,
                size: 16,
                color: AppColors.onSignal,
              ),
              onTap: onReport,
            ),
          ),
        ],
      ),
    );
  }
}

/// One line of the feed: a day label or a sighting.
sealed class _FeedLine {
  const _FeedLine();
}

class _DayLine extends _FeedLine {
  const _DayLine(this.day);

  final DateTime day;
}

class _SightingLine extends _FeedLine {
  const _SightingLine(this.sighting, this.position);

  final SightingWithDetails sighting;

  /// Position among sightings only, for the staggered entrance.
  final int position;
}

/// The table dates back to 1758 and consecutive rows can be days apart, so a
/// flat list of species reads like the catalogue. Grouping by day makes it the
/// log it is, and no query has to change.
List<_FeedLine> _linesByDay(List<SightingWithDetails> items) {
  final lines = <_FeedLine>[];
  DateTime? day;
  var position = 0;
  for (final sighting in items) {
    final observed = DateUtils.dateOnly(sighting.observedAt.toLocal());
    if (observed != day) {
      lines.add(_DayLine(observed));
      day = observed;
    }
    lines.add(_SightingLine(sighting, position++));
  }
  return lines;
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.day});

  final DateTime day;

  String get _label {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) return 'TODAY';
    if (day == DateTime(now.year, now.month, now.day - 1)) return 'YESTERDAY';
    return DateFormat('d MMM yyyy').format(day).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: 2),
      child: Row(
        children: [
          Text(
            _label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: ink3On(context),
                  letterSpacing: 0.8,
                ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Container(height: 1, color: ruleOn(context))),
        ],
      ),
    );
  }
}

class _AnimatedSightingCard extends StatefulWidget {
  const _AnimatedSightingCard({
    required this.index,
    required this.child,
  });

  final int index;
  final Widget child;

  @override
  State<_AnimatedSightingCard> createState() => _AnimatedSightingCardState();
}

class _AnimatedSightingCardState extends State<_AnimatedSightingCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    // Only the first six stagger; the rest arrive with them, so a paged
    // feed never queues a second of entrances (ux-animation stagger cap).
    final delayIndex = widget.index > 6 ? 6 : widget.index;
    final delay = Duration(milliseconds: delayIndex * 55);
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _offset = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(_opacity);
    Future.delayed(delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A list that staggers in on every visit is motion nobody asked for; with
    // reduced motion the card is simply there.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _offset,
        child: widget.child,
      ),
    );
  }
}

/// One feed card at its loaded size: thumb stamp left, two text lines.
class _FeedCardSkeleton extends StatelessWidget {
  const _FeedCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 76,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cardOn(context),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: const Row(
        children: [
          SkeletonBox(width: 56, height: 56, radius: AppRadius.sm),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SkeletonBox(width: 150, height: 20),
                SizedBox(height: 4),
                SkeletonBox(width: 90, height: 11),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SightingCardContent extends StatelessWidget {
  const _SightingCardContent({
    required this.id,
    required this.speciesId,
    required this.imageUrl,
    required this.title,
    required this.site,
    required this.count,
    required this.confidence,
    this.onTap,
    this.onLongPress,
  });

  final String id;
  final String speciesId;
  final String? imageUrl;
  final String title;
  final String? site;
  final int count;

  /// Null on bulk imports, whose default `likely` would be the same on every
  /// row; only a human-entered record carries a stamp.
  final ConfidenceLevel? confidence;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final meta = [
      if (site != null) site!,
      if (count > 1) '×$count',
    ].join('  ·  ');
    // One label for the row: species, site/count, and the confidence word
    // the stamp only draws.
    final semanticsLabel = [
      title,
      if (meta.isNotEmpty) meta,
      if (confidence != null) '${confidence!.name} confidence',
    ].join('. ');

    return Semantics(
      button: onTap != null,
      label: semanticsLabel,
      excludeSemantics: true,
      onTap: onTap,
      onLongPress: onLongPress,
      child: ExcludeSemantics(
        child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        focusColor: AppColors.data.withValues(alpha: 0.12),
        hoverColor: AppColors.data.withValues(alpha: 0.08),
        child: Container(
          margin: const EdgeInsets.only(bottom: 9),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: cardOn(context),
            borderRadius: BorderRadius.circular(AppRadius.md),
            boxShadow: softShadow(context, y: 5, blur: 14),
          ),
          child: Row(
            children: [
              // The thumb is never absent: the sighting's own photo rides the
              // species photo, which rides the generated thumb. Only 1% of
              // sightings carry a photo of their own (measured 2026-12-10),
              // while 87% of the rest have a species photo to show.
              Hero(
                tag: 'species-$speciesId',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: imageUrl != null
                        ? CachedNetworkImage(
                            imageUrl: imageUrl!,
                            fit: BoxFit.cover,
                            fadeInDuration:
                                MediaQuery.maybeDisableAnimationsOf(context) ??
                                        false
                                    ? Duration.zero
                                    : const Duration(milliseconds: 200),
                            fadeInCurve: Curves.easeOut,
                            placeholder: (_, __) => SpeciesThumb(
                              width: 56,
                              height: 56,
                              variant: speciesId.hashCode,
                            ),
                            errorWidget: (_, __, ___) => SpeciesThumb(
                              width: 56,
                              height: 56,
                              variant: speciesId.hashCode,
                            ),
                          )
                        : SpeciesThumb(
                            width: 56,
                            height: 56,
                            variant: speciesId.hashCode,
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
                      title,
                      style: textTheme.headlineLarge?.copyWith(fontSize: 20),
                      // Two lines: the species name is what the row is
                      // scanned for (01b: cut mid-word at one line).
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        meta,
                        style: textTheme.labelSmall?.copyWith(
                          color: ink2On(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              if (confidence != null) ...[
                const SizedBox(width: AppSpacing.sm),
                _ConfidenceStamp(confidence: confidence!),
              ],
            ],
          ),
        ),
      ),
      ),
      ),
    );
  }
}

class _ConfidenceStamp extends StatelessWidget {
  const _ConfidenceStamp({required this.confidence});

  final ConfidenceLevel confidence;

  @override
  Widget build(BuildContext context) {
    final (label, filled, color) = switch (confidence) {
      ConfidenceLevel.certain => ('CERTAIN', true, AppColors.deep),
      ConfidenceLevel.likely => ('LIKELY', false, AppColors.deep),
      ConfidenceLevel.uncertain => ('UNCERTAIN', false, ink3On(context)),
    };

    return Semantics(
      label: '${label.toLowerCase()} confidence',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: filled ? color : null,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: color),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: filled ? AppColors.onDeep : color,
                letterSpacing: 0.8,
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
    );
  }
}

/// "Removed" placeholder for sightings that were soft-deleted on the
/// server. Renders gracefully without crashing on null related rows.
class _RemovedSightingCard extends StatelessWidget {
  const _RemovedSightingCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: scheme.outline)),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: scheme.outline),
            ),
            child: Icon(
              Icons.remove_circle_outline,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Sighting removed',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  'This record is no longer available.',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
