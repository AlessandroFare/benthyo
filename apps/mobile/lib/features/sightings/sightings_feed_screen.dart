import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/mascot/benthyo_mascot.dart';
import '../../core/models/enums.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/paging.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/main_navigation.dart';
import '../dive_sites/widgets/species_picker_sheet.dart';
import 'sightings_providers.dart';
import 'suggest_correction_sheet.dart';

/// Sightings feed as a ruled chart list: photo stamps, species names in
/// Barlow Condensed, a tonal confidence stamp.
class SightingsFeedScreen extends ConsumerStatefulWidget {
  const SightingsFeedScreen({super.key});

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
    final currentUser = ref.watch(currentUserProvider);
    final dateFormat = DateFormat.yMMMd().add_jm();
    final scheme = Theme.of(context).colorScheme;

    return AppScaffold(
      title: 'Sightings',
      showBack: false,
      bottomNavigationBar: const MainNavigationBar(currentRoute: '/sightings'),
      body: Column(
        children: [
          _SightingsHeader(
            count: feedAsync.valueOrNull?.length,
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
                hintText: 'Search species or dive site',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: searching
                    ? IconButton(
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
              isEmpty: (items) => items.isEmpty,
              empty: searching
                  ? EmptyState(
                      icon: Icons.search_off,
                      title: 'No sightings match "$_query"',
                      subtitle: 'Try a species name, or the site you dived.',
                    )
                  : EmptyState(
                      mascot: MascotMood.hello,
                      title: 'No sightings yet',
                      subtitle:
                          'Log your first underwater observation\nto start your life list.',
                      actionLabel: 'Report first sighting',
                      onAction: () => context.push('/sightings/add'),
                    ),
              data: (items) => RefreshIndicator(
                onRefresh: () async {
                  HapticFeedback.selectionClick();
                  if (searching) {
                    ref.invalidate(sightingsSearchProvider(_query));
                    return;
                  }
                  ref.read(sightingsFeedPagesProvider.notifier).state = 1;
                  ref.invalidate(sightingsFeedProvider);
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
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.xl * 2,
                    ),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox.shrink(),
                    itemBuilder: (context, index) {
                      final s = items[index];
                      final canCorrect =
                          currentUser != null && s.userId != currentUser.id;
                      return _AnimatedSightingCard(
                        index: index,
                        child: s.isRemoved
                            ? const _RemovedSightingCard()
                            : _SightingCardContent(
                                id: s.id,
                                imageUrl: s.speciesImageUrl,
                                title: s.speciesName ??
                                    s.speciesScientificName ??
                                    'Unknown',
                                subtitle:
                                    '${s.siteName ?? 'Unknown site'}  ·  ${dateFormat.format(s.observedAt)}',
                                confidence: s.confidenceLevel,
                                onTap: () =>
                                    context.push('/species/${s.speciesId}'),
                                onLongPress: canCorrect
                                    ? () async {
                                        final species =
                                            await SpeciesPickerSheet.pick(
                                                context);
                                        if (species != null && context.mounted) {
                                          await showSuggestCorrectionSheet(
                                            context,
                                            ref,
                                            sightingId: s.id,
                                            proposedSpeciesId: species.id,
                                          );
                                        }
                                      }
                                    : null,
                              ),
                      );
                    },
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

class _SightingsHeader extends StatelessWidget {
  const _SightingsHeader({required this.count, required this.onReport});

  final int? count;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'LIFE LIST',
                      style: text.labelMedium?.copyWith(
                        color: AppColors.ink3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      count == null
                          ? 'Sightings'
                          : '$count ${count == 1 ? 'sighting' : 'sightings'}',
                      style: text.titleSmall?.copyWith(color: AppColors.ink2),
                    ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: onReport,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  backgroundColor: AppColors.signal,
                  foregroundColor: AppColors.onSignal,
                  textStyle: text.labelLarge?.copyWith(
                    fontSize: 15,
                    color: AppColors.onSignal,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_a_photo_outlined, size: 18),
                    SizedBox(width: 6),
                    Text('Report'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(height: 1, color: AppColors.rule),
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
    final delayIndex = widget.index > 12 ? 12 : widget.index;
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

class _SightingCardContent extends StatelessWidget {
  const _SightingCardContent({
    required this.id,
    required this.imageUrl,
    required this.title,
    required this.subtitle,
    required this.confidence,
    this.onTap,
    this.onLongPress,
  });

  final String id;
  final String? imageUrl;
  final String title;
  final String subtitle;
  final ConfidenceLevel confidence;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        focusColor: AppColors.data.withValues(alpha: 0.12),
        hoverColor: AppColors.data.withValues(alpha: 0.08),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.rule)),
          ),
          child: Row(
            children: [
              if (imageUrl != null) ...[
                Hero(
                  tag: 'sighting-photo-$id',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: SizedBox(
                      width: 56,
                      height: 56,
                      child: CachedNetworkImage(
                        imageUrl: imageUrl!,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => Container(
                          color: scheme.surfaceContainerHighest,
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
                          color: scheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.image_not_supported_outlined,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: textTheme.headlineLarge?.copyWith(fontSize: 20),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.ink2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              _ConfidenceStamp(confidence: confidence),
            ],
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
      ConfidenceLevel.uncertain => ('UNCERTAIN', false, AppColors.ink3),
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
