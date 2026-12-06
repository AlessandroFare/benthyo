import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/mascot/benthyo_mascot.dart';
import '../../core/models/dive_log.dart';
import '../../core/models/enums.dart';
import '../../core/settings/units.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/navigation/tab_scroll_registry.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/utils/num_x.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/main_navigation.dart';
import '../../core/widgets/ocean_card.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/staggered_list_animation.dart';
import '../discovery/widgets/conservation_alerts_section.dart';
import '../sync/dead_letter_providers.dart';
import 'dive_logs_providers.dart';
import 'export/dive_export_service.dart';
import 'paper_logbook_providers.dart';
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

    visible.sort((a, b) => switch (_sort) {
          _LogSort.newest => b.diveDate.compareTo(a.diveDate),
          _LogSort.oldest => a.diveDate.compareTo(b.diveDate),
          _LogSort.deepest => b.maxDepthM.compareTo(a.maxDepthM),
          _LogSort.longest => b.durationMin.compareTo(a.durationMin),
        },);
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

    return AppScaffold(
      title: 'My Dives',
      scrollController: TabScrollRegistry.controllerFor('/dive-logs'),
      showBack: false,
      bottomNavigationBar: const MainNavigationBar(currentRoute: '/dive-logs'),
      actions: [
        IconButton(
          icon: const Icon(Icons.flash_on_outlined),
          tooltip: 'Quick log',
          onPressed: () => context.push('/dive-logs/quick'),
        ),
        IconButton(
          icon: const Icon(Icons.upload_file_outlined),
          tooltip: 'Import dives',
          onPressed: () => context.push('/dive-logs/import'),
        ),
        IconButton(
          icon: const Icon(Icons.watch_outlined),
          tooltip: 'From dive computer',
          onPressed: () => context.push('/dive-logs/ble'),
        ),
        IconButton(
          icon: const Icon(Icons.download_outlined),
          tooltip: 'Export logbook (CSV)',
          onPressed: () async {
            if (logs.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('No dives to export yet.')),
              );
              return;
            }
            await DiveExportService.shareCsv(logs, siteNames: siteNames);
          },
        ),
      ],
      body: Column(
        children: [
          _SearchRow(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            onClear: _query.isEmpty ? null : _clearSearch,
            sort: _sort,
            onSortChanged: (value) => setState(() => _sort = value),
          ),
          const _OfflineStrip(),
          const SurfaceIntervalBanner(),
          const ConservationAlertsSection(),
          Expanded(
            child: AsyncValueWidget(
              value: logsAsync,
              error: (error, _) => _LogbookError(
                message: 'Check your connection and try again.',
                onRetry: () => ref.invalidate(diveLogsProvider),
              ),
              loading: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                itemCount: 6,
                itemBuilder: (_, __) => Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: ShimmerSkeleton(
                    child: Container(
                      height: 84,
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                      ),
                    ),
                  ),
                ),
              ),
              isEmpty: (logs) => logs.isEmpty,
              empty: EmptyState(
                mascot: MascotMood.hello,
                title: 'No dives logged yet',
                subtitle:
                    'Start tracking your underwater adventures.\nEvery dive tells a story.',
                actionLabel: 'Log your first dive',
                onAction: () => context.push('/dive-logs/create'),
              ),
              data: (logs) {
                final visible = _filterAndSort(logs, siteNames);
                if (visible.isEmpty) {
                  return _NoMatches(onClear: _clearSearch);
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    // iOS answers the pull with a click; without it the
                    // indicator spins in silence.
                    HapticFeedback.selectionClick();
                    ref.invalidate(diveLogsProvider);
                  },
                  color: scheme.onSurface,
                  child: StaggeredListAnimation(
                    controller: TabScrollRegistry.controllerFor('/dive-logs'),
                    children: [
                      _LogbookHeader(
                        count: visible.length,
                        total: logs.length,
                        priorDives: paper.priorDives,
                        priorMinutes: paper.priorBottomTimeMinutes,
                        loggedMinutes: logs.fold<int>(
                          0,
                          (sum, log) => sum + log.durationMin,
                        ),
                        onLogDive: () => context.push('/dive-logs/create'),
                      ),
                      ...visible.map((log) {
                        return _DiveLogRow(
                          key: ValueKey(log.id),
                          units: units,
                          date: log.diveDate.formattedDate(languageCode),
                          siteName: log.siteName,
                          depth: log.maxDepthM,
                          duration: log.durationMin,
                          diveType: log.diveType,
                          gasMix: log.gasMix.label,
                          rating: log.rating,
                          synced: log.syncedAt != null,
                          onTap: () => context.push('/dive-logs/${log.id}'),
                        );
                      }),
                    ],
                  ),
                );
              },
            ),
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
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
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
                hintText: 'Search site, buddy, notes',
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
            tooltip: 'Sort dives',
            initialValue: sort,
            onSelected: onSortChanged,
            itemBuilder: (context) => [
              for (final option in _LogSort.values)
                PopupMenuItem(value: option, child: Text(option.label)),
            ],
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                border: Border.all(color: scheme.outline),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.sort,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    sort.label,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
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
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 6,
          ),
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
  const _NoMatches({required this.onClear});

  final VoidCallback onClear;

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
              'Try another site, buddy or year.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
                onPressed: onClear, child: const Text('Clear search'),),
          ],
        ),
      ),
    );
  }
}

class _LogbookHeader extends StatelessWidget {
  const _LogbookHeader({
    required this.count,
    required this.total,
    required this.priorDives,
    required this.priorMinutes,
    required this.loggedMinutes,
    required this.onLogDive,
  });

  final int count;
  final int total;
  final int priorDives;
  final int priorMinutes;
  final int loggedMinutes;
  final VoidCallback onLogDive;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final countLabel = count == total
        ? '${count.humanizedCount()} ${count == 1 ? 'dive' : 'dives'}'
        : '${count.humanizedCount()} of ${total.humanizedCount()} dives';
    // A paper logbook counts towards the lifetime total, so a diver moving
    // from paper sees their real number and not just the Benthyo dives.
    final lifetimeDives = priorDives + total;
    final lifetimeHours = ((priorMinutes + loggedMinutes) / 60).round();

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
                      'DIVE LOG',
                      style: text.labelMedium?.copyWith(
                        color: ink3On(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      countLabel,
                      style: text.titleSmall?.copyWith(color: ink2On(context)),
                    ),
                    if (priorDives > 0 || priorMinutes > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Lifetime · $lifetimeDives dives · $lifetimeHours h',
                          style: text.labelSmall?.copyWith(
                            color: ink3On(context),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: onLogDive,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  backgroundColor: AppColors.signal,
                  foregroundColor: AppColors.onSignal,
                  textStyle: text.labelLarge?.copyWith(
                    fontSize: 15,
                    color: AppColors.onSignal,
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add, size: 18),
                    SizedBox(width: 4),
                    Text('Log a dive'),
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

class _DiveLogRow extends StatelessWidget {
  const _DiveLogRow({
    super.key,
    required this.units,
    required this.date,
    required this.depth,
    required this.duration,
    required this.diveType,
    required this.gasMix,
    required this.synced,
    this.siteName,
    this.rating,
    this.onTap,
  });

  final Units units;
  final String date;
  final String? siteName;
  final double depth;
  final int duration;
  final DiveType diveType;
  final String gasMix;
  final int? rating;
  final bool synced;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final meta = <String>[
      '$duration min',
      if (diveType == DiveType.scuba) gasMix else diveType.label,
      if (rating != null) '$rating/5',
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Material(
        color: AppColors.raised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: const BorderSide(color: AppColors.rule),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              14,
              AppSpacing.md,
              14,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        date.toUpperCase(),
                        style: text.labelSmall?.copyWith(
                          color: ink3On(context),
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        siteName ?? 'Unnamed dive',
                        style: text.headlineLarge?.copyWith(fontSize: 20),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        meta.join('  ·  '),
                        style: text.labelSmall?.copyWith(color: ink2On(context)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (!synced) ...[
                        const SizedBox(height: 6),
                        const OceanBadge(
                          label: 'Pending sync',
                          color: AppColors.deep,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${units.displayDepth(depth)}',
                      style: text.displayMedium,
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
                const SizedBox(width: 2),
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
    );
  }
}
