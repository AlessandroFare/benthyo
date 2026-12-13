import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/mascot/benthyo_mascot.dart';
import '../../core/models/dive_log.dart';
import '../../core/models/enums.dart';
import '../../core/settings/units.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/navigation/tab_scroll_registry.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/glass_hero_chip.dart';
import '../../core/widgets/main_navigation.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/sparkline.dart';
import '../../core/widgets/ui_kit.dart';
import '../../core/widgets/wave_header.dart';
import '../discovery/widgets/conservation_alerts_section.dart';
import '../sync/dead_letter_providers.dart';
import 'dive_logs_providers.dart';
import 'export/dive_export_service.dart';
import 'paper_logbook_providers.dart';
import 'widgets/dive_profile_chart.dart';
import 'widgets/surface_interval_banner.dart';

enum _LogSort { newest, oldest, deepest, longest }

extension on _LogSort {
  String get label => switch (this) {
        _LogSort.newest => 'Newest',
        _LogSort.oldest => 'Oldest',
        _LogSort.deepest => 'Deepest',
        _LogSort.longest => 'Longest',
      };
}

class DiveLogListScreen extends ConsumerStatefulWidget {
  const DiveLogListScreen({super.key});

  @override
  ConsumerState<DiveLogListScreen> createState() => _DiveLogListScreenState();
}

class _DiveLogListScreenState extends ConsumerState<DiveLogListScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  _LogSort _sort = _LogSort.newest;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<DiveLog> _filterAndSort(
    List<DiveLog> logs,
    Map<String, String> siteNames,
  ) {
    final q = _query.trim().toLowerCase();
    final visible = q.isEmpty
        ? [...logs]
        : logs.where((log) {
            final site =
                log.diveSiteId == null ? '' : siteNames[log.diveSiteId] ?? '';
            return site.toLowerCase().contains(q) ||
                (log.buddyName ?? '').toLowerCase().contains(q) ||
                (log.notes ?? '').toLowerCase().contains(q) ||
                log.diveDate.toIso8601String().contains(q);
          }).toList();

    visible.sort(
      (a, b) => switch (_sort) {
        _LogSort.newest => b.diveDate.compareTo(a.diveDate),
        _LogSort.oldest => a.diveDate.compareTo(b.diveDate),
        _LogSort.deepest => b.maxDepthM.compareTo(a.maxDepthM),
        _LogSort.longest => b.durationMin.compareTo(a.durationMin),
      },
    );
    return visible;
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(diveLogsProvider);
    final units = ref.watch(unitsProvider);
    final paper =
        ref.watch(paperLogbookProvider).valueOrNull ?? PaperLogbook.empty;
    // Site names ride along with each log (dive_sites(name) embed), so a site
    // outside the first page of the catalogue still resolves a name.
    final logs = logsAsync.valueOrNull ?? const <DiveLog>[];
    final siteNames = <String, String>{
      for (final log in logs)
        if (log.diveSiteId != null && log.siteName != null)
          log.diveSiteId!: log.siteName!,
    };
    final languageCode = Localizations.localeOf(context).languageCode;
    final scheme = Theme.of(context).colorScheme;
    final paperMinutes = paper.priorBottomTimeMinutes;
    final loggedMinutes =
        logs.fold<int>(0, (sum, log) => sum + log.durationMin);
    final lifetimeDives = paper.priorDives + logs.length;
    final lifetimeHours = ((paperMinutes + loggedMinutes) / 60).round();
    final maxDepth =
        logs.isEmpty ? 0.0 : logs.map((l) => l.maxDepthM).reduce(math.max);
    // First load only: a refresh keeps the last data on screen, so the hero
    // stats must not fall back to skeleton (or false zeroes) then.
    final isInitialLoading = logsAsync.isLoading && logs.isEmpty;

    return AppScaffold(
      showBack: false,
      scrollController: TabScrollRegistry.controllerFor('/dive-logs'),
      bottomNavigationBar: const MainNavigationBar(currentRoute: '/dive-logs'),
      body: RefreshIndicator(
        onRefresh: () async {
          // iOS answers the pull with a click; without it the indicator spins
          // in silence.
          await HapticFeedback.selectionClick();
          ref.invalidate(diveLogsProvider);
        },
        color: scheme.onSurface,
        child: CustomScrollView(
          controller: TabScrollRegistry.controllerFor('/dive-logs'),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: _DivesHero(
                dives: lifetimeDives,
                hours: lifetimeHours,
                maxDepth: '${units.displayDepth(maxDepth)}',
                maxDepthUnit: units.isMetric ? 'M' : 'FT',
                monthCounts: _monthCounts(logs),
                loading: isInitialLoading,
                onImport: () => context.push('/dive-logs/import'),
                onLogDive: () => context.push('/dive-logs/create'),
                onQuickLog: () => context.push('/dive-logs/quick'),
                onExport: () async {
                  // While the first load is in flight an empty list is not a
                  // fact yet: stay quiet instead of a false "nothing to export".
                  if (isInitialLoading) return;
                  if (logs.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('No dives to export yet.')),
                    );
                    return;
                  }
                  await DiveExportService.shareCsv(logs, siteNames: siteNames);
                },
              ),
            ),
            SliverToBoxAdapter(
              child: _SearchRow(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                onClear: _query.isEmpty ? null : _clearSearch,
                sort: _sort,
                onSortChanged: (value) => setState(() => _sort = value),
              ),
            ),
            const SliverToBoxAdapter(child: _OfflineStrip()),
            const SliverToBoxAdapter(child: SurfaceIntervalBanner()),
            const SliverToBoxAdapter(child: ConservationAlertsSection()),
            ..._contentSlivers(logsAsync, logs, siteNames, units, languageCode),
            // Clears the floating tab bar, now that the body runs under it.
            const SliverToBoxAdapter(
              child: SizedBox(height: 116),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _contentSlivers(
    AsyncValue<List<DiveLog>> logsAsync,
    List<DiveLog> logs,
    Map<String, String> siteNames,
    Units units,
    String languageCode,
  ) {
    final scheme = Theme.of(context).colorScheme;

    if (logsAsync.isLoading && logs.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Column(
            children: [
              // The month header the real list opens with, so the rows do
              // not jump down when the data lands.
              const Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    SkeletonBox(width: 96, height: 11),
                    Spacer(),
                    SkeletonBox(width: 54, height: 11),
                  ],
                ),
              ),
              for (var i = 0; i < 6; i++)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  // Typed like _DiveLogRow: date/site/meta lines on the
                  // left, the big depth figure on the right.
                  child: AppSkeleton(
                    enabled: true,
                    child: Container(
                      height: 92,
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(AppRadius.list),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.fromLTRB(14, 12, 10, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SkeletonBox(width: 84, height: 11),
                                  SizedBox(height: 6),
                                  SkeletonBox(width: 150, height: 23),
                                  SizedBox(height: 6),
                                  SkeletonBox(width: 110, height: 11),
                                ],
                              ),
                            ),
                            SizedBox(width: AppSpacing.sm),
                            SkeletonBox(width: 54, height: 40),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ];
    }

    if (logsAsync.hasError && logs.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _LogbookError(
            message: 'Check your connection and try again.',
            onRetry: () => ref.invalidate(diveLogsProvider),
          ),
        ),
      ];
    }

    if (logs.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            mascot: MascotMood.hello,
            title: 'No dives logged yet',
            subtitle:
                'Start tracking your underwater adventures.\nEvery dive tells a story.',
            actionLabel: 'Log your first dive',
            onAction: () => context.push('/dive-logs/create'),
          ),
        ),
      ];
    }

    final visible = _filterAndSort(logs, siteNames);
    if (visible.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _NoMatches(onClear: _clearSearch, query: _query.trim()),
        ),
      ];
    }

    final slivers = <Widget>[];
    DateTime? month;
    for (var i = 0; i < visible.length; i++) {
      final log = visible[i];
      final m = DateTime(log.diveDate.year, log.diveDate.month);
      if (month == null || m != month) {
        month = m;
        final count = visible
            .where(
              (l) => l.diveDate.year == m.year && l.diveDate.month == m.month,
            )
            .length;
        slivers.add(
          SliverToBoxAdapter(
            child: _MonthHeader(
              label: _monthLabel(m, languageCode),
              count: count,
            ),
          ),
        );
      }
      final samples = log.profileSamples
          .map(DiveProfileSample.fromJson)
          .where((s) => s.depthM >= 0)
          .toList();
      slivers.add(
        SliverToBoxAdapter(
          child: _DiveLogRow(
            key: ValueKey(log.id),
            units: units,
            diveDate: log.diveDate,
            languageCode: languageCode,
            siteName: log.siteName,
            depth: log.maxDepthM,
            duration: log.durationMin,
            diveType: log.diveType,
            gasMix: log.gasMix.label,
            diveNumber: log.diveNumber,
            rating: log.rating,
            synced: log.syncedAt != null,
            profile: samples.length >= 2
                ? samples.map((s) => s.depthM).toList()
                : const [],
            onTap: () => context.push('/dive-logs/${log.id}'),
            // First six rows offset, the rest arrive with the sixth: a long
            // list must not queue a second-long settle (ux-animation).
            ).enter(context, order: i < 6 ? i : 6),
        ),
      );
    }
    return slivers;
  }

  static String _monthLabel(DateTime m, String languageCode) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[m.month - 1]} ${m.year}';
  }

  /// Dives per month over the last twelve months, oldest first.
  static List<int> _monthCounts(List<DiveLog> logs) {
    final now = DateTime.now();
    return List.generate(12, (i) {
      final month = DateTime(now.year, now.month - 11 + i);
      return logs
          .where(
            (l) =>
                l.diveDate.year == month.year &&
                l.diveDate.month == month.month,
          )
          .length;
    });
  }
}

class _DivesHero extends StatelessWidget {
  const _DivesHero({
    required this.dives,
    required this.hours,
    required this.maxDepth,
    required this.maxDepthUnit,
    required this.monthCounts,
    required this.loading,
    required this.onImport,
    required this.onLogDive,
    required this.onQuickLog,
    required this.onExport,
  });

  final int dives;
  final int hours;
  final String maxDepth;
  final String maxDepthUnit;
  final List<int> monthCounts;

  /// True only on the first load (no logs yet): the stats show skeleton
  /// shapes instead of false zeroes.
  final bool loading;
  final VoidCallback onImport;
  final VoidCallback onLogDive;
  final VoidCallback onQuickLog;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final text = Theme.of(context).textTheme;

    return WaveHeader(
      deep: true,
      waveHeight: 40,
      image: const AssetImage('assets/heroes/my-dives-hero.jpg'),
      imageCredit: 'FGBNMS/Eckert · Wikimedia Commons (PD)',
      padding: EdgeInsets.fromLTRB(20, topInset + 14, 20, 40 + AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'My Dives',
                  style: text.displayLarge?.copyWith(
                    color: Colors.white,
                    fontSize: 34,
                    height: 1,
                  ),
                ),
              ),
              // Icon-only hero targets: 48dp squares with the label on the
              // tooltip/semantics, so the title row never overflows even at
              // textScale 2.0 (the labelled chips needed a stacked branch).
              GlassHeroChip(
                icon: Icons.cloud_upload_outlined,
                label: 'Import',
                iconOnly: true,
                onTap: onImport,
              ),
              const SizedBox(width: 8),
              GlassHeroChip(
                icon: Icons.ios_share,
                label: 'Export',
                iconOnly: true,
                onTap: onExport,
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Skeleton at the real stat sizes on the first load: real zeroes
          // would claim "0 dives" before the logbook has answered.
          if (loading)
            ExcludeSemantics(
              child: AppSkeleton(
                enabled: true,
                // Gate-finale: Wrap (was Row) so the stats reflow instead of
                // overflowing at textScale 2.0; identical one-line layout
                // at scale 1.
                child: Wrap(
                  spacing: 22,
                  runSpacing: 12,
                  children: [
                    _HeroStat(
                      value: '$dives',
                      label: 'Dives',
                      loading: true,
                      skeletonWidth: 48,
                    ),
                    _HeroStat(
                      value: '${hours}h',
                      label: 'Bottom time',
                      loading: true,
                      skeletonWidth: 64,
                    ),
                    _HeroStat(
                      value: '$maxDepth $maxDepthUnit',
                      label: 'Max depth',
                      loading: true,
                      skeletonWidth: 88,
                    ),
                  ],
                ),
              ),
            )
          else
            // Gate-finale: Wrap (was Row, +335px overflow at textScale 2.0).
            Wrap(
              spacing: 22,
              runSpacing: 12,
              children: [
                _HeroStat(value: '$dives', label: 'Dives'),
                _HeroStat(value: '${hours}h', label: 'Bottom time'),
                _HeroStat(
                  value: '$maxDepth $maxDepthUnit',
                  label: 'Max depth',
                ),
              ],
            ),
          const SizedBox(height: 18),
          // The chart gets its own glass panel (mockup pattern): on a photo
          // hero the bars must sit on a calm ground, not on the picture.
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            decoration: BoxDecoration(
              color: AppColors.abyss.withValues(alpha: 0.38),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            child: _ActivityBars(counts: monthCounts),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                // button (03 §1.2/§5): white-on-glass over the photo hero
                // read as a ghost, not as the action to take.
                child: Semantics(
                  button: true,
                  label: 'Log a dive',
                  onTap: onLogDive,
                  child: ExcludeSemantics(
                    child: AppCta(
                      label: 'Log a dive',
                      icon: Icons.add,
                      onTap: onLogDive,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // The forty-second entry for a dive already in the water.
              Semantics(
                button: true,
                label: 'Quick log',
                onTap: onQuickLog,
                child: ExcludeSemantics(
                  child: AppIconButton(
                    icon: Icons.bolt,
                    tooltip: 'Quick log',
                    dark: true,
                    size: 54,
                    onTap: onQuickLog,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.value,
    required this.label,
    this.loading = false,
    this.skeletonWidth = 54,
  });

  final String value;
  final String label;

  /// Placeholder at the real figure/label sizes (40dp value, micro-label
  /// below) while the first load is in flight; [value] is not shown then.
  final bool loading;
  final double skeletonWidth;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(width: skeletonWidth, height: 40),
          const SizedBox(height: 2),
          const SkeletonBox(width: 56, height: 11),
        ],
      );
    }
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: text.displayMedium?.copyWith(
            color: Colors.white,
            fontSize: 40,
            height: 1,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label.toUpperCase(),
          style: text.labelSmall?.copyWith(
            color: AppColors.mint,
            letterSpacing: 1.1,
          ),
        ),
      ],
    );
  }
}

/// Twelve bars with their months: the shape of the year, readable, with this
/// month in white so the eye lands on where the diver is now.
class _ActivityBars extends StatelessWidget {
  const _ActivityBars({required this.counts});

  final List<int> counts;

  static const _initials = [
    'J',
    'F',
    'M',
    'A',
    'M',
    'J',
    'J',
    'A',
    'S',
    'O',
    'N',
    'D',
  ];

  @override
  Widget build(BuildContext context) {
    final maxCount = counts.isEmpty ? 0 : counts.reduce(math.max);
    final now = DateTime.now().month - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'DIVE ACTIVITY',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
            const Spacer(),
            Text(
              'Last 12 months',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.45),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 58,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < counts.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Tooltip(
                    message:
                        '${counts[i]} ${counts[i] == 1 ? 'dive' : 'dives'}',
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (counts[i] > 0)
                          Text(
                            '${counts[i]}',
                            style: TextStyle(
                              fontFamily: monoFont,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(
                                alpha: i == now ? 0.95 : 0.58,
                              ),
                            ),
                          ),
                        const SizedBox(height: 3),
                        Container(
                          height: maxCount == 0
                              ? 8
                              : 8 + (counts[i] / maxCount) * 38,
                          decoration: BoxDecoration(
                            color: i == now
                                ? Colors.white
                                : Colors.white.withValues(
                                    alpha: counts[i] == 0 ? 0.14 : 0.34,
                                  ),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                              bottom: Radius.circular(2),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Container(
          height: 1,
          color: Colors.white.withValues(alpha: 0.14),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < counts.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _initials[i % 12],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: i == now ? FontWeight.w700 : FontWeight.w500,
                    color:
                        Colors.white.withValues(alpha: i == now ? 0.9 : 0.42),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label.toUpperCase(),
              style: text.labelSmall?.copyWith(
                color: ink3On(context),
                letterSpacing: 1.2,
              ),
            ),
          ),
          Text(
            '$count ${count == 1 ? 'dive' : 'dives'}',
            style: text.labelSmall?.copyWith(color: ink3On(context)),
          ),
        ],
      ),
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.sort,
    required this.onSortChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  final _LogSort sort;
  final ValueChanged<_LogSort> onSortChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                // A true label, not a hint that vanishes while typing: it
                // stays as the field name for assistive tech (tips #11).
                labelText: 'Search site, buddy, notes',
                floatingLabelBehavior: FloatingLabelBehavior.never,
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(left: 12, right: 8),
                  child: Icon(Icons.search, size: 18),
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 36,
                  minHeight: 36,
                ),
                suffixIcon: onClear == null
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: onClear,
                      ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          PopupMenuButton<_LogSort>(
            // The tooltip is the button's accessible name: it carries the
            // active sort, not just the action.
            tooltip: 'Sort dives: ${sort.label}',
            initialValue: sort,
            onSelected: onSortChanged,
            itemBuilder: (context) => [
              for (final option in _LogSort.values)
                PopupMenuItem(value: option, child: Text(option.label)),
            ],
            // AppChip without onTap has no 48px hit wrapper (the popup owns
            // the tap), so the popup child itself carries the 48px minimum.
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Center(
                child: AppChip(
                  label: sort.label,
                  leading: Icon(Icons.sort, size: 15, color: ink2On(context)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineStrip extends ConsumerWidget {
  const _OfflineStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(isOnlineStreamProvider).valueOrNull;
    final parked = ref.watch(deadLetterProvider);
    final scheme = Theme.of(context).colorScheme;

    // Parked writes are permanent failures: show them where dives are read,
    // not only in Settings.
    if (online != false && parked.isEmpty) return const SizedBox.shrink();

    final text = online == false
        ? 'OFFLINE · SHOWING SAVED DIVES'
        : parked.length == 1
            ? "1 DIVE COULDN'T SYNC · TAP TO RETRY"
            : "${parked.length} DIVES COULDN'T SYNC · TAP TO RETRY";
    final failed = online != false;
    final color = failed ? scheme.onErrorContainer : scheme.onSurfaceVariant;

    return Material(
      color: failed ? scheme.errorContainer : scheme.surfaceContainerHighest,
      child: InkWell(
        onTap: failed
            ? () => ref.read(deadLetterProvider.notifier).retryAll()
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          // The strip is a tap-to-retry target: keep its hit area at 48dp
          // instead of the ~28dp of the bare text row.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
            children: [
              Icon(Icons.cloud_off_outlined, size: 13, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: color,
                        letterSpacing: 1,
                      ),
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

class _LogbookError extends StatelessWidget {
  const _LogbookError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 28, color: scheme.error),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Logbook unavailable',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _NoMatches extends StatelessWidget {
  const _NoMatches({required this.onClear, required this.query});

  final VoidCallback onClear;

  /// The active search text, already in hand: the empty names it instead
  /// of a generic "try again" (S5-2).
  final String query;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BenthyoMascot(
              mood: MascotMood.think,
              width: 92,
              showShadow: true,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'No dives match',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              query.isEmpty
                  ? 'Try another site, buddy or year.'
                  : 'Nothing matches "$query". Try another site, buddy or year.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
              onPressed: onClear,
              child: const Text('Clear search'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiveLogRow extends StatelessWidget {
  const _DiveLogRow({
    super.key,
    required this.units,
    required this.diveDate,
    required this.languageCode,
    required this.depth,
    required this.duration,
    required this.diveType,
    required this.gasMix,
    required this.diveNumber,
    required this.synced,
    required this.profile,
    this.siteName,
    this.rating,
    this.onTap,
  });

  final Units units;
  final DateTime diveDate;
  final String languageCode;
  final String? siteName;
  final double depth;
  final int duration;
  final DiveType diveType;
  final String gasMix;
  final int? diveNumber;
  final int? rating;
  final bool synced;
  final List<double> profile;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final meta = <String>[
      '$duration min',
      if (diveType == DiveType.scuba) gasMix else diveType.label,
      if (diveNumber != null && siteName != null) '#$diveNumber',
      if (rating != null) '$rating/5',
    ];

    final title = siteName ??
        (diveNumber != null ? 'Dive #$diveNumber' : 'Unnamed dive');
    final semanticsLabel = [
      title,
      diveDate.formattedDate(languageCode),
      meta.join(', '),
      '${units.displayDepth(depth)} ${units.isMetric ? 'm' : 'ft'}',
      if (!synced) 'Pending sync',
    ].join('. ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      // One label for the whole row: screen readers should not have to
      // stitch date, title, meta and depth together from fragments.
      child: Semantics(
        button: true,
        label: semanticsLabel,
        onTap: onTap,
        child: ExcludeSemantics(
          child: AppCard(
        onTap: onTap,
        padding: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              // The day leads, the month under it, a hairline between the
              // date and the dive itself.
              SizedBox(
                width: 44,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      DateFormat('d').format(diveDate),
                      style: text.displayMedium?.copyWith(
                        fontSize: 26,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DateFormat('MMM', languageCode)
                          .format(diveDate)
                          .toUpperCase(),
                      style: text.labelSmall?.copyWith(
                        color: ink3On(context),
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(width: 1, height: 44, color: cardRuleOn(context)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: text.headlineLarge?.copyWith(fontSize: 23),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      meta.join('  ·  '),
                      style: text.labelSmall?.copyWith(color: ink2On(context)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (profile.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.md),
                        child: Sparkline(
                          values: profile,
                          height: 28,
                          color: AppColors.deep,
                        ),
                      ),
                    ],
                    if (!synced) ...[
                      const SizedBox(height: 6),
                      const AppBadge(
                        label: 'Pending sync',
                        tone: BadgeTone.warn,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${units.displayDepth(depth)}',
                    style: text.displayMedium?.copyWith(fontSize: 40),
                  ),
                  Text(
                    units.isMetric ? 'M' : 'FT',
                    style: text.labelSmall?.copyWith(
                      color: ink3On(context),
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: ink3On(context),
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
