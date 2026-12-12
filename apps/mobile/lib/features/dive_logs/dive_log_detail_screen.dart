import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config/api_config.dart';
import '../../core/models/dive_log.dart';
import '../../core/models/enums.dart';
import '../../core/models/sighting.dart';
import '../../core/models/training.dart';
import '../../core/settings/units.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/spring_sheet.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/utils/num_x.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/shimmer_skeleton.dart';
import '../../core/widgets/species_thumb.dart';
import '../../core/widgets/video_player_screen.dart';
import '../../core/widgets/wheel_picker_sheet.dart';
import '../../core/widgets/ui_kit.dart';
import '../dive_sites/dive_sites_providers.dart';
import '../gear/gear_providers.dart';
import '../operators/operators_providers.dart';
import '../sightings/sightings_providers.dart';
import 'training_providers.dart';
import '../social/widgets/send_dive_sheet.dart';
import '../uploads/uploads_repository.dart';
import 'dive_logs_providers.dart';
import 'export/dive_export_service.dart';
import 'widgets/dive_profile_chart.dart';

/// The photos a diver has placed on the profile, in chart coordinates.
List<DiveProfilePin> _pinsFor(DiveLog log) {
  final pins = <DiveProfilePin>[];
  for (var i = 0; i < log.mediaUrls.length; i++) {
    final url = log.mediaUrls[i];
    final minutes = i < log.mediaTimes.length ? log.mediaTimes[i] : null;
    if (minutes == null || isVideoUrl(url)) continue;
    pins.add(DiveProfilePin(timeSec: minutes * 60, url: url));
  }
  return pins;
}

/// Opens one dive photo full screen, or plays a video. Shared by the photo
/// strip and the thumbnails on the profile.
void showDiveMedia(BuildContext context, String url) {
  if (isVideoUrl(url)) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => VideoPlayerScreen(url: url)),
    );
    return;
  }
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      backgroundColor: AppColors.chartGround,
      child: InteractiveViewer(
        child: AppNetworkImage(
          url,
          cacheWidth: 1200,
          fit: BoxFit.contain,
          webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
          errorBuilder: (_, __, ___) => SizedBox(
            height: 200,
            child: Center(
              child: Icon(Icons.broken_image_outlined, color: ink3On(context)),
            ),
          ),
        ),
      ),
    ),
  );
}

class DiveLogDetailScreen extends ConsumerWidget {
  const DiveLogDetailScreen({super.key, required this.logId});

  final String logId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logAsync = ref.watch(diveLogProvider(logId));
    final units = ref.watch(unitsProvider);
    final languageCode = Localizations.localeOf(context).languageCode;
    final textTheme = Theme.of(context).textTheme;

    final me = ref.watch(currentUserProvider);

    return Scaffold(
      body: AsyncValueWidget(
        value: logAsync,
        // Typed skeleton at the real header/profile/fact sizes: a load past
        // 1s must not sit on the default spinner (01b).
        loading: const _DiveLogDetailSkeleton(),
        onRetry: () => ref.invalidate(diveLogProvider(logId)),
        data: (log) {
          if (log == null) {
            return EmptyState(
              icon: Icons.scuba_diving_outlined,
              title: 'Dive log not found',
              subtitle: 'This dive is not in your logbook.',
              actionLabel: 'Go back',
              onAction: () => context.canPop() ? context.pop() : null,
            );
          }
          final sac = _sacLpm(log);
          final gearNames = ref
                  .watch(gearItemsProvider)
                  .valueOrNull
                  ?.where((g) => log.gearItemIds.contains(g.id))
                  .map((g) => g.name)
                  .toList() ??
              const <String>[];
          // The log stores only the site id; the name belongs in the header.
          final site = log.diveSiteId == null
              ? null
              : ref.watch(diveSiteProvider(log.diveSiteId!)).valueOrNull;
          final diveCenter = log.operatorId == null
              ? null
              : ref.watch(operatorProvider(log.operatorId!)).valueOrNull;
          final topInset = MediaQuery.paddingOf(context).top;
          return Stack(
            children: [
              ListView(
                padding: EdgeInsets.only(
                  top: topInset + 64,
                  bottom: BottomPadding.of(context, minimum: AppSpacing.xl),
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          [
                            log.diveDate
                                .formattedLongDate(languageCode)
                                .toUpperCase(),
                            if (log.entryTime != null) _hm(log.entryTime!),
                          ].join(' · '),
                          style: textTheme.labelSmall?.copyWith(
                            color: ink3On(context),
                            letterSpacing: 1.1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          site?.name ?? 'Dive log',
                          style: textTheme.displayLarge?.copyWith(
                            fontSize: 36,
                            height: 1.02,
                          ),
                        ),
                        if (site?.region != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              site!.region!,
                              style: textTheme.bodyMedium?.copyWith(
                                color: ink2On(context),
                              ),
                            ),
                          ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (log.diveNumber != null)
                              _MetaPill(label: 'Dive #${log.diveNumber}'),
                            if (log.loggedByOperatorId != null)
                              const _MetaPill(
                                label: 'Entered by the centre',
                                icon: Icons.edit_note,
                              )
                            else if (log.verifiedAt != null)
                              const _MetaPill(
                                label: 'Verified by the centre',
                                icon: Icons.verified,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.md,
                      0,
                    ),
                    child: _ProfileCard(log: log, units: units),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      0,
                    ),
                    child: _FactGrid(log: log, units: units),
                  ),
                  _MediaSection(log: log),
                  _MarineLifeSection(log: log),
                  _DetailCard(
                    title: 'Dive',
                    icon: Icons.scuba_diving_outlined,
                    entries: [
                      ('Type', log.diveType.label),
                      if (log.logKind == LogKind.training) ('Log', 'Training'),
                      if (diveCenter != null) ('Dive center', diveCenter.name),
                      if (log.waterEntry != null)
                        ('Water entry', log.waterEntry!.label),
                      if (log.entryTime != null) ('Entry', _hm(log.entryTime!)),
                      if (log.exitTime != null) ('Exit', _hm(log.exitTime!)),
                      if (log.entryLat != null && log.entryLng != null)
                        (
                          'Entry GPS',
                          '${log.entryLat!.toStringAsFixed(5)}, '
                              '${log.entryLng!.toStringAsFixed(5)}',
                        ),
                      if (log.exitLat != null && log.exitLng != null)
                        (
                          'Exit GPS',
                          '${log.exitLat!.toStringAsFixed(5)}, '
                              '${log.exitLng!.toStringAsFixed(5)}',
                        ),
                      if (log.avgDepthM != null)
                        ('Avg depth', units.depth(log.avgDepthM!)),
                      ('Duration', '${log.durationMin} min'),
                      if (log.diveType == DiveType.scuba) ...[
                        ('Gas mix', log.gasMix.label),
                        if (log.tankSizeL != null)
                          ('Tank', units.volume(log.tankSizeL!)),
                        if (log.cylinderMaterial != null)
                          ('Cylinder', log.cylinderMaterial!.label),
                        if (log.o2Pct != null) ('Oxygen', '${log.o2Pct}%'),
                        if (log.n2Pct != null) ('Nitrogen', '${log.n2Pct}%'),
                        if (log.hePct != null) ('Helium', '${log.hePct}%'),
                      ],
                    ],
                  ),
                  _TrainingSection(log: log),
                  _DetailCard(
                    title: 'Conditions',
                    icon: Icons.waves,
                    entries: [
                      if (log.waterType != null)
                        ('Water type', log.waterType!.label),
                      if (log.bodyOfWater != null)
                        ('Body of water', log.bodyOfWater!.label),
                      if (log.visibilityM != null)
                        ('Visibility', units.depth(log.visibilityM!)),
                      if (log.currentStrength != null)
                        ('Current', log.currentStrength!.label),
                      if (log.surgeStrength != null)
                        ('Surge', log.surgeStrength!.label),
                      if (log.waterTempSurfaceC != null)
                        (
                          'Surface temp',
                          units.temperature(log.waterTempSurfaceC!),
                        ),
                      if (log.waterTempBottomC != null)
                        (
                          'Bottom temp',
                          units.temperature(log.waterTempBottomC!),
                        ),
                      if (log.diveType == DiveType.scuba) ...[
                        if (log.tankStartBar != null)
                          ('Start pressure', units.pressure(log.tankStartBar!)),
                        if (log.tankEndBar != null)
                          ('End pressure', units.pressure(log.tankEndBar!)),
                        if (sac != null) ('SAC / RMV', units.sac(sac)),
                      ],
                    ],
                  ),
                  _DetailCard(
                    title: 'Weather',
                    icon: Icons.wb_sunny_outlined,
                    entries: [
                      if (log.sky != null) ('Sky', log.sky!.label),
                      if (log.airTempC != null)
                        ('Air temp', units.temperature(log.airTempC!)),
                      if (log.windStrength != null)
                        ('Wind', log.windStrength!.label),
                      if (log.swellM != null)
                        ('Swell', units.waveHeight(log.swellM!)),
                    ],
                  ),
                  _DetailCard(
                    title: 'Exposure & gear',
                    icon: Icons.checkroom,
                    entries: [
                      if (log.suitType != null) ('Suit', log.suitType!.label),
                      if (log.weightKg != null)
                        ('Weight', units.weight(log.weightKg!)),
                      if (log.weightFeel != null)
                        ('Weight feel', log.weightFeel!.label),
                      if (gearNames.isNotEmpty) ('Gear', gearNames.join(', ')),
                    ],
                  ),
                  _DetailCard(
                    title: 'Buddy & rating',
                    icon: Icons.people_outline,
                    entries: [
                      if (log.buddyName != null) ('Buddy', log.buddyName!),
                      if (log.rating != null) ('Rating', '${log.rating}/5'),
                    ],
                  ),
                  _DetailCard(
                    title: 'Notes',
                    icon: Icons.notes,
                    child: log.notes == null
                        ? null
                        : Text(
                            log.notes!,
                            style: textTheme.bodyMedium?.copyWith(height: 1.5),
                          ),
                  ),
                  if (log.syncedAt == null) const _PendingSyncNotice(),
                ],
              ),
              Positioned(
                left: AppSpacing.md,
                right: AppSpacing.md,
                top: topInset + 6,
                child: Row(
                  children: [
                    AppIconButton.back(context, onTap: () => context.pop()),
                    const Spacer(),
                    _HeaderButton(
                      icon: Icons.ios_share,
                      tooltip: 'Share dive',
                      onTap: () => _shareDive(context, ref, log),
                    ),
                    if (me != null && log.userId == me.id) ...[
                      const SizedBox(width: AppSpacing.sm),
                      PopupMenuButton<String>(
                        tooltip: 'More actions',
                        offset: const Offset(0, 46),
                        onSelected: (value) {
                          if (value == 'edit') {
                            context.push('/dive-logs/${log.id}/edit');
                          }
                          if (value == 'export') {
                            _showExportSheet(context, ref, log);
                          }
                          if (value == 'send') {
                            _sendToBuddy(context, ref, log);
                          }
                          if (value == 'delete') {
                            _confirmDelete(context, ref, log);
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit dive log'),
                          ),
                          PopupMenuItem(
                            value: 'export',
                            child: Text('Export dive log'),
                          ),
                          PopupMenuItem(
                            value: 'send',
                            child: Text('Send to a buddy'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete dive'),
                          ),
                        ],
                        // 44dp circle, 48dp hit area (03 §3); the popup
                        // button owns the tap, tooltip and expanded state.
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          child: const Center(
                            child: _HeaderCircle(icon: Icons.more_horiz),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Typed placeholder while the dive row loads: the header block, the depth
/// profile card (190dp chart) and the fact cards, at their real sizes.
/// Dummy shapes are paint only; semantics are excluded.
class _DiveLogDetailSkeleton extends StatelessWidget {
  const _DiveLogDetailSkeleton();

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return ExcludeSemantics(
      child: AppSkeleton(
        enabled: true,
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.only(
            top: topInset + 64,
            bottom: AppSpacing.xl,
          ),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 190, height: 11),
                  SizedBox(height: 6),
                  SkeletonBox(width: 240, height: 36),
                  SizedBox(height: 10),
                  Row(
                    children: [
                      SkeletonBox(width: 90, height: 24, radius: AppRadius.full),
                      SizedBox(width: 8),
                      SkeletonBox(width: 150, height: 24, radius: AppRadius.full),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
                0,
              ),
              child: Container(
                height: 238,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                decoration: BoxDecoration(
                  color: cardOn(context),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: ruleOn(context)),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SkeletonBox(width: 110, height: 11),
                        Spacer(),
                        SkeletonBox(width: 130, height: 11),
                      ],
                    ),
                    SizedBox(height: 8),
                    SkeletonBox(height: 190, radius: AppRadius.lg),
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                0,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: SkeletonBox(height: 68, radius: AppRadius.lg)),
                      SizedBox(width: AppSpacing.sm + 2),
                      Expanded(child: SkeletonBox(height: 68, radius: AppRadius.lg)),
                    ],
                  ),
                  SizedBox(height: AppSpacing.sm + 2),
                  Row(
                    children: [
                      Expanded(child: SkeletonBox(height: 68, radius: AppRadius.lg)),
                      SizedBox(width: AppSpacing.sm + 2),
                      Expanded(child: SkeletonBox(height: 68, radius: AppRadius.lg)),
                    ],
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

/// A one-line summary plus the dive's link, for the system share sheet.
Future<void> _shareDive(
  BuildContext context,
  WidgetRef ref,
  DiveLog log,
) async {
  final site = log.diveSiteId == null
      ? null
      : await ref.read(diveSiteProvider(log.diveSiteId!).future);
  if (!context.mounted) return;
  final units = ref.read(unitsProvider);
  final where = site?.name ?? 'a dive';
  await SharePlus.instance.share(
    ShareParams(
      text: 'I logged $where \u00b7 ${units.depth(log.maxDepthM)} \u00b7 '
          '${log.durationMin} min \u00b7 '
          '${DateFormat.yMMMd().format(log.diveDate)}\n'
          '${ApiConfig.shareLink('/dive-logs/${log.id}')}',
      subject: 'Dive on Benthyo',
    ),
  );
}

Future<void> _sendToBuddy(
  BuildContext context,
  WidgetRef ref,
  DiveLog log,
) async {
  final site = log.diveSiteId == null
      ? null
      : await ref.read(diveSiteProvider(log.diveSiteId!).future);
  if (!context.mounted) return;
  await showSendDiveSheet(context, ref, log, siteName: site?.name);
}

void _showExportSheet(BuildContext context, WidgetRef ref, DiveLog log) {
  showSpringBottomSheet<void>(
    context: context,
    builder: (sheetCtx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(
                bottom: AppSpacing.sm,
                top: AppSpacing.xs,
              ),
              child: Text(
                'Export dive log',
                style: Theme.of(sheetCtx).textTheme.titleLarge,
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.map_outlined),
              title: const Text('GPX (GPS Exchange Format)'),
              subtitle:
                  const Text('Compatible with Subsurface, Garmin Connect'),
              onTap: () async {
                Navigator.pop(sheetCtx);
                double? latitude;
                double? longitude;
                final siteId = log.diveSiteId;
                if (siteId != null) {
                  try {
                    final site =
                        await ref.read(diveSiteProvider(siteId).future);
                    latitude = site?.location.latitude;
                    longitude = site?.location.longitude;
                  } catch (_) {
                    // Site lookup failed (offline): export without GPS.
                  }
                }
                await DiveExportService.share(
                  log,
                  DiveExportFormat.gpx,
                  latitude: latitude,
                  longitude: longitude,
                );
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.scuba_diving_outlined),
              title: const Text('UDDF (Universal Dive Data Format)'),
              subtitle:
                  const Text('Compatible with Subsurface, DivingLog, Dive+'),
              onTap: () {
                Navigator.pop(sheetCtx);
                DiveExportService.share(log, DiveExportFormat.uddf);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.table_chart_outlined),
              title: const Text('CSV (spreadsheet)'),
              subtitle: const Text(
                'One row, metric units — Excel, Numbers, Sheets',
              ),
              onTap: () async {
                Navigator.pop(sheetCtx);
                String? name;
                final siteId = log.diveSiteId;
                if (siteId != null) {
                  try {
                    name =
                        (await ref.read(diveSiteProvider(siteId).future))?.name;
                  } catch (_) {
                    // Site lookup failed (offline): export without the name.
                  }
                }
                await DiveExportService.share(
                  log,
                  DiveExportFormat.csv,
                  siteName: name,
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _confirmDelete(
  BuildContext context,
  WidgetRef ref,
  DiveLog log,
) async {
  final confirmed = await showAppConfirmDialog(
    context,
    title: 'Delete this dive?',
    message: 'The log is removed from your logbook. This cannot be undone.',
    confirmLabel: 'Delete',
    destructive: true,
  );
  if (confirmed != true || !context.mounted) return;

  try {
    await ref.read(diveLogsRepositoryProvider).delete(
          id: log.id,
          isOnline: await ref.read(isOnlineProvider.future),
        );
    ref.invalidate(diveLogsProvider);
    ref.invalidate(diveLogProvider(log.id));
    if (!context.mounted) return;
    AppMessenger.success(context, 'Dive deleted.');
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/dive-logs');
    }
  } catch (error) {
    if (!context.mounted) return;
    AppMessenger.error(context, "Couldn't delete the dive. Try again.");
  }
}

String _hm(DateTime time) => DateFormat.Hm().format(time.toLocal());

/// Surface air consumption in litres per minute. Needs the tank and an
/// average depth: using max depth would overstate the rate.
double? _sacLpm(DiveLog log) {
  final start = log.tankStartBar;
  final end = log.tankEndBar;
  final size = log.tankSizeL;
  final avg = log.avgDepthM;
  if (start == null || end == null || size == null || avg == null) return null;
  return calculateSacLpm(
    durationMin: log.durationMin,
    tankStartBar: start,
    tankEndBar: end,
    tankSizeL: size,
    avgDepthM: avg,
  );
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.deep.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: AppColors.deep),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.secondary,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Depth profile in a data card: the curve when the computer recorded one,
/// otherwise the summary alone.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.log, required this.units});

  final DiveLog log;
  final Units units;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final samples = log.profileSamples.map(DiveProfileSample.fromJson).toList();
    final hasProfile = samples.length >= 2;
    final maxTimeSec = samples.isEmpty
        ? 0.0
        : samples.map((s) => s.timeSec).reduce((a, b) => a > b ? a : b);
    final durationMin =
        maxTimeSec > 0 ? (maxTimeSec / 60).round() : log.durationMin;
    final maxLabel = units.depth(log.maxDepthM);
    final avgLabel = log.avgDepthM == null ? null : units.depth(log.avgDepthM!);

    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      radius: AppRadius.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'DEPTH / TIME',
                style: textTheme.labelMedium?.copyWith(
                  color: ink3On(context),
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              Text(
                'Max $maxLabel${avgLabel == null ? '' : ' · Avg $avgLabel'}',
                style: textTheme.bodySmall?.copyWith(color: ink2On(context)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (hasProfile) ...[
            DiveProfileChart(
              samples: samples,
              units: units,
              pins: _pinsFor(log),
              height: 190,
              showHeader: false,
              onTapPin: (pin) => showDiveMedia(context, pin.url),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final label in [
                    '0',
                    '${(durationMin / 3).round()}',
                    '${(durationMin * 2 / 3).round()}',
                    '$durationMin min',
                  ])
                    Text(
                      label,
                      style: textTheme.labelSmall?.copyWith(
                        color: ink3On(context),
                      ),
                    ),
                ],
              ),
            ),
          ] else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 26),
              child: Center(
                child: Text(
                  'No depth profile recorded for this dive.',
                  style: textTheme.bodySmall?.copyWith(color: ink3On(context)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The four facts a diver checks first: gas (or type), temperature,
/// visibility and buddy.
class _FactGrid extends StatelessWidget {
  const _FactGrid({required this.log, required this.units});

  final DiveLog log;
  final Units units;

  @override
  Widget build(BuildContext context) {
    final scuba = log.diveType == DiveType.scuba;
    final gas = scuba
        ? '${log.gasMix.label}'
            '${log.o2Pct == null ? '' : ' ${log.o2Pct}%'}'
        : log.diveType.label;
    final waterTemp = log.waterTempBottomC ?? log.waterTempSurfaceC;

    // Only recorded facts get a card: an unrecorded temperature, visibility
    // or buddy is absent here, not a "—" dressed up as data (01b). The
    // sections below stay the place where the same facts are spelled out.
    final facts = <(IconData, String, String)>[
      (Icons.air, gas, scuba ? 'Gas' : 'Dive type'),
      if (waterTemp != null)
        (
          Icons.thermostat_outlined,
          units.temperature(waterTemp),
          'Temperature',
        ),
      if (log.visibilityM != null)
        (
          Icons.visibility_outlined,
          units.depth(log.visibilityM!),
          'Visibility',
        ),
      if (log.buddyName?.trim().isNotEmpty ?? false)
        (Icons.person_outline, log.buddyName!, 'Buddy'),
    ];

    return Column(
      children: [
        for (var i = 0; i < facts.length; i += 2) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm + 2),
          Row(
            children: [
              Expanded(
                child: _FactCard(
                  icon: facts[i].$1,
                  value: facts[i].$2,
                  label: facts[i].$3,
                ),
              ),
              if (i + 1 < facts.length) ...[
                const SizedBox(width: AppSpacing.sm + 2),
                Expanded(
                  child: _FactCard(
                    icon: facts[i + 1].$1,
                    value: facts[i + 1].$2,
                    label: facts[i + 1].$3,
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _FactCard extends StatelessWidget {
  const _FactCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(14),
      radius: AppRadius.lg,
      child: Row(
        children: [
          Icon(icon, size: 22, color: AppColors.deep),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.displaySmall?.copyWith(
                    fontSize: 21,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: ink3On(context),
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

class _HeaderCircle extends StatelessWidget {
  const _HeaderCircle({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: cardOn(context),
        shape: BoxShape.circle,
        border: Border.all(color: ruleOn(context)),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(icon, size: 20, color: inkOn(context)),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // The circle stays 44dp visually; the hit area grows to 48dp and the
    // button role/name come from Semantics, not the tooltip alone.
    return Semantics(
      button: true,
      label: tooltip,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Tooltip(
          message: tooltip,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Center(child: _HeaderCircle(icon: icon)),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value, {this.border = true});

  final String label;
  final String value;
  final bool border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 4,
      ),
      decoration: border
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: ruleOn(context))),
            )
          : null,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label.toUpperCase(),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: ink3On(context),
                    letterSpacing: 1.2,
                  ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              value,
              // Values sit in a right column: tabular figures keep their
              // digits the same width row to row (tips #17).
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

/// A labelled group of detail rows in its own card, the way the log's
/// sections read on the detail screen. Renders nothing when it has no rows,
/// so every entry can be listed conditionally.
class _DetailCard extends StatelessWidget {
  const _DetailCard({
    required this.title,
    required this.icon,
    this.entries = const [],
    this.child,
  });

  final String title;
  final IconData icon;
  final List<(String, String)> entries;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty && child == null) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        0,
      ),
      child: AppCard(
        padding: EdgeInsets.zero,
        radius: AppRadius.lg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: Row(
                children: [
                  Icon(icon, size: 16, color: AppColors.deep),
                  const SizedBox(width: 8),
                  Text(
                    title.toUpperCase(),
                    style: textTheme.labelMedium?.copyWith(
                      color: ink3On(context),
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: ruleOn(context)),
            for (var i = 0; i < entries.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  indent: 14,
                  endIndent: 14,
                  color: ruleOn(context),
                ),
              _DetailRow(entries[i].$1, entries[i].$2, border: false),
            ],
            if (child != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                child: child!,
              ),
          ],
        ),
      ),
    );
  }
}

/// Marine life recorded on this dive (the ScubaSpot "AI-spotted" panel), read
/// from `sightings.dive_log_id`. Adding here pre-fills the site and the dive.
class _MarineLifeSection extends ConsumerWidget {
  const _MarineLifeSection({required this.log});

  final DiveLog log;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final params = <String, String>{
      'diveLogId': log.id,
      if (log.diveSiteId != null) 'siteId': log.diveSiteId!,
    };
    final query = Uri(queryParameters: params).query;
    await context.push('/sightings/add?$query');
    ref.invalidate(sightingsForDiveProvider(log.id));
    ref.invalidate(userSightingsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sightingsAsync = ref.watch(sightingsForDiveProvider(log.id));
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Marine life',
          trailing: TextButton.icon(
            onPressed: () => _add(context, ref),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Spot'),
          ),
        ),
        AsyncValueWidget(
          value: sightingsAsync,
          onRetry: () => ref.invalidate(sightingsForDiveProvider(log.id)),
          isEmpty: (items) => items.isEmpty,
          empty: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: Text(
              'Nothing spotted yet. Add the species you saw on this dive.',
              style: textTheme.bodySmall?.copyWith(color: ink3On(context)),
            ),
          ),
          data: (items) => Column(
            children: [
              for (var i = 0; i < items.length; i++)
                _MarineLifeRow(sighting: items[i], variant: i),
            ],
          ),
        ),
      ],
    );
  }
}

class _MarineLifeRow extends StatelessWidget {
  const _MarineLifeRow({required this.sighting, required this.variant});

  final SightingWithDetails sighting;
  final int variant;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final imageUrl = sighting.photoUrls.firstOrNull ?? sighting.speciesImageUrl;
    final title =
        sighting.speciesName ?? sighting.speciesScientificName ?? 'Species';
    final (confidenceLabel, color) = switch (sighting.confidenceLevel) {
      ConfidenceLevel.certain => ('CERTAIN', AppColors.deep),
      ConfidenceLevel.likely => ('LIKELY', AppColors.deep),
      ConfidenceLevel.uncertain => ('UNCERTAIN', ink3On(context)),
    };
    final verified = sighting.verifiedBy != null;
    final semanticsLabel = [
      title,
      if (sighting.count > 1) 'x${sighting.count.humanizedCount()}',
      if (sighting.speciesScientificName != null &&
          sighting.speciesScientificName != title)
        sighting.speciesScientificName!,
      verified ? 'Verified' : confidenceLabel,
    ].join('. ');

    // One label for the whole row (name, latin, confidence word): the
    // stamp draws the state, the label says it.
    return Semantics(
      button: true,
      label: semanticsLabel,
      onTap: () => context.push('/species/${sighting.speciesId}'),
      child: ExcludeSemantics(
        child: InkWell(
          onTap: () => context.push('/species/${sighting.speciesId}'),
          child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: ruleOn(context))),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: SizedBox(
                width: 48,
                height: 48,
                child: imageUrl != null
                    ? CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        // Same gated 200ms fade as AppNetworkImage: the
                        // package default ran 500ms ease-in, ungated.
                        fadeInDuration:
                            MediaQuery.maybeDisableAnimationsOf(context) ??
                                false
                            ? Duration.zero
                            : const Duration(milliseconds: 200),
                        fadeInCurve: Curves.easeOut,
                        // R2 has no CORS headers yet, so web needs the <img>
                        // fallback rather than a CanvasKit fetch.
                        placeholder: (_, __) => SpeciesThumb(
                          width: 48,
                          height: 48,
                          variant: variant,
                        ),
                        errorWidget: (_, __, ___) => SpeciesThumb(
                          width: 48,
                          height: 48,
                          variant: variant,
                        ),
                      )
                    : SpeciesThumb(width: 48, height: 48, variant: variant),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (sighting.speciesScientificName != null &&
                      sighting.speciesName != null)
                    Text(
                      sighting.speciesScientificName!,
                      style: textTheme.labelSmall?.copyWith(
                        color: ink3On(context),
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (sighting.count > 1) ...[
                        Text(
                          '×${sighting.count.humanizedCount()}',
                          style: textTheme.labelSmall?.copyWith(color: color),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                      ],
                      Text(
                        verified ? 'VERIFIED' : confidenceLabel,
                        style: textTheme.labelSmall?.copyWith(
                          color: verified ? AppColors.signal : color,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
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
    );
  }
}

class _PendingSyncNotice extends StatelessWidget {
  const _PendingSyncNotice();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        0,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm + 4),
        decoration: BoxDecoration(
          color: AppColors.data.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: AppColors.deep.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            const Icon(Icons.sync_outlined, size: 16, color: AppColors.deep),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                'Saved on device — will sync when online.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.secondary,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One photo or video in the strip. A photo that has been placed on the dive
/// profile carries a small minute badge; long-pressing it moves or clears that
/// placement.
class _MediaTile extends StatelessWidget {
  const _MediaTile({
    required this.url,
    required this.minutes,
    required this.onTap,
    this.onLongPress,
  });

  final String url;
  final int? minutes;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final tile = ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: isVideoUrl(url) ? _video() : _photo(),
    );
    final child = minutes == null
        ? tile
        : Stack(
            children: [
              tile,
              Positioned(
                left: 4,
                bottom: 4,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  color: AppColors.chartGround.withValues(alpha: 0.82),
                  child: Text(
                    '$minutes min',
                    style: const TextStyle(
                      color: AppColors.chartInk,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          );
    final isVideo = isVideoUrl(url);
    return Semantics(
      button: true,
      label: isVideo
          ? 'Dive video'
          : minutes != null
              ? 'Dive photo, placed at $minutes minutes'
              : 'Dive photo',
      onTap: onTap,
      onLongPress: onLongPress == null ? null : () => onLongPress!(),
      child: ExcludeSemantics(
        child: GestureDetector(
          onTap: onTap,
          onLongPress: onLongPress,
          child: child,
        ),
      ),
    );
  }

  Widget _photo() {
    return AppNetworkImage(
      url,
      cacheWidth: 240,
      width: 104,
      height: 104,
      fit: BoxFit.cover,
      // R2 serves images without CORS headers, so on web the CanvasKit fetch
      // fails; the HTML <img> fallback is not subject to same-origin policy.
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      errorBuilder: (_, __, ___) => Container(
        width: 104,
        height: 104,
        color: AppColors.rule,
        // No BuildContext inside errorBuilder; the tile background is the fixed
        // light `rule`, so the fixed ink3 is the correct contrast here.
        child: const Icon(Icons.broken_image_outlined, color: AppColors.ink3),
      ),
    );
  }

  /// A video tile: the app cannot cheaply render a first frame, so the tile is
  /// a labelled play badge; the tap opens the player.
  Widget _video() {
    return Container(
      width: 104,
      height: 104,
      color: AppColors.deep,
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.play_circle_fill, color: Colors.white, size: 36),
          SizedBox(height: AppSpacing.xs),
          Text('Video', style: TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
    );
  }
}

/// Photos and video on the dive. Uploads go to R2 when the API presign is
/// reachable and to Supabase Storage when it is not; the resulting URLs are
/// appended to the log's `media_urls`.
class _MediaSection extends ConsumerStatefulWidget {
  const _MediaSection({required this.log});

  final DiveLog log;

  @override
  ConsumerState<_MediaSection> createState() => _MediaSectionState();
}

class _MediaSectionState extends ConsumerState<_MediaSection> {
  bool _busy = false;

  Future<void> _add() async {
    final picked = await ImagePicker().pickMultiImage(
      imageQuality: 82,
      maxWidth: 2000,
    );
    if (picked.isEmpty) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(uploadsRepositoryProvider);
      final urls = <String>[];
      for (final file in picked.take(6)) {
        urls.add(
          await repo.uploadBytes(
            bytes: await file.readAsBytes(),
            contentType: contentTypeForPath(file.name),
            folder: 'dive-logs',
          ),
        );
      }
      // Append without touching the rest of the log: an edit elsewhere must
      // never wipe the photos.
      await _appendUrls(urls);
    } catch (error) {
      if (mounted) {
        AppMessenger.error(
          context,
          'Could not add photos. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addVideo() async {
    final picked = await ImagePicker().pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(minutes: 5),
    );
    if (picked == null) return;
    setState(() => _busy = true);
    try {
      final url = await ref.read(uploadsRepositoryProvider).uploadBytes(
            bytes: await picked.readAsBytes(),
            contentType: picked.mimeType ?? contentTypeForPath(picked.name),
            folder: 'dive-logs',
          );
      await _appendUrls([url]);
    } catch (error) {
      if (mounted) {
        AppMessenger.error(
          context,
          'Could not add the video. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _appendUrls(List<String> urls) async {
    final client = ref.read(supabaseClientProvider);
    final row = await client
        .from('dive_logs')
        .select('media_urls, media_times')
        .eq('id', widget.log.id)
        .maybeSingle();
    final current = (row?['media_urls'] as List<dynamic>? ?? [])
        .map((e) => e as String)
        .toList();
    // `media_times` is index-aligned with `media_urls`; a new photo starts
    // unplaced, so the array is padded to match.
    final times = (row?['media_times'] as List<dynamic>? ?? [])
        .map((e) => (e as num?)?.toInt())
        .toList();
    while (times.length < current.length) {
      times.add(null);
    }
    await client.from('dive_logs').update({
      'media_urls': [...current, ...urls],
      'media_times': [...times, ...List<int?>.filled(urls.length, null)],
    }).eq('id', widget.log.id);
    ref.invalidate(diveLogProvider(widget.log.id));
    ref.invalidate(diveLogsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.log.mediaUrls;
    final times = _paddedTimes();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Photos & video',
          trailing: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      onPressed: _add,
                      icon: const Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 18,
                      ),
                      label: const Text('Add'),
                    ),
                    TextButton.icon(
                      onPressed: _addVideo,
                      icon: const Icon(Icons.videocam_outlined, size: 18),
                      label: const Text('Video'),
                    ),
                  ],
                ),
        ),
        if (urls.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: Text(
              'No photos yet. Add the ones from the boat.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: ink3On(context)),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (var i = 0; i < urls.length; i++)
                  _MediaTile(
                    url: urls[i],
                    minutes: i < times.length ? times[i] : null,
                    onTap: () => _open(context, urls[i]),
                    // Only a still can go on the profile; a video has no
                    // single moment to pin.
                    onLongPress:
                        isVideoUrl(urls[i]) ? null : () => _placeOnProfile(i),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  void _open(BuildContext context, String url) => showDiveMedia(context, url);

  /// Index-aligned copy of `media_times`, long enough for every URL.
  List<int?> _paddedTimes() {
    final times = [...widget.log.mediaTimes];
    while (times.length < widget.log.mediaUrls.length) {
      times.add(null);
    }
    return times;
  }

  Future<void> _saveTimes(List<int?> times) async {
    await ref
        .read(supabaseClientProvider)
        .from('dive_logs')
        .update({'media_times': times}).eq('id', widget.log.id);
    ref.invalidate(diveLogProvider(widget.log.id));
    ref.invalidate(diveLogsProvider);
  }

  /// Place a photo at a minute on the profile, or take it off again. Photos
  /// are added the day after the dive, so the diver tells us when it was.
  Future<void> _placeOnProfile(int index) async {
    final times = _paddedTimes();
    final placed = index < times.length ? times[index] : null;
    final duration = widget.log.durationMin > 0 ? widget.log.durationMin : 60;
    final action = await showOptionSheet<String>(
      context: context,
      title: 'On the dive profile',
      options: [if (placed != null) 'clear', 'place'],
      labelBuilder: (option) => switch (option) {
        'clear' => 'Remove from the profile',
        _ =>
          placed == null ? 'Place on the profile' : 'Move from minute $placed',
      },
    );
    if (action == null || !mounted) return;
    if (action == 'clear') {
      times[index] = null;
      await _saveTimes(times);
      return;
    }
    final picked = await showWheelPickerSheet<int>(
      context: context,
      title: 'Minutes into the dive',
      values: List.generate(duration + 1, (i) => i),
      initialValue: placed ?? (duration ~/ 2),
      labelBuilder: (v) => '$v min',
    );
    if (picked == null) return;
    times[index] = picked;
    await _saveTimes(times);
  }
}

/// The course, checklist and instructor verification of a training dive. Empty
/// for a recreational dive, so the detail screen can place it unconditionally.
class _TrainingSection extends ConsumerWidget {
  const _TrainingSection({required this.log});

  final DiveLog log;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (log.logKind != LogKind.training) return const SizedBox.shrink();
    final courseName = ref
        .watch(trainingCoursesProvider)
        .valueOrNull
        ?.where((c) => c.id == log.trainingCourseId)
        .firstOrNull
        ?.name;
    final skills =
        ref.watch(diveLogSkillsProvider(log.id)).valueOrNull ?? const [];
    final verification =
        ref.watch(diveLogVerificationProvider(log.id)).valueOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Training'),
        if (courseName != null) _DetailRow('Course', courseName),
        if (skills.isNotEmpty)
          _DetailRow(
            'Skills',
            '${skills.where((s) => s.completed).length} of ${skills.length}',
          ),
        for (final s in skills)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 6,
            ),
            child: Row(
              children: [
                Icon(
                  s.completed
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: s.completed ? AppColors.deep : ink3On(context),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    s.skillName,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: _VerificationCard(log: log, verification: verification),
        ),
      ],
    );
  }
}

/// The dive's verification state, and the two things the diver can do with it:
/// send it to an instructor, or send it again after being asked to.
class _VerificationCard extends ConsumerStatefulWidget {
  const _VerificationCard({required this.log, required this.verification});

  final DiveLog log;
  final DiveLogVerification? verification;

  @override
  ConsumerState<_VerificationCard> createState() => _VerificationCardState();
}

class _VerificationCardState extends ConsumerState<_VerificationCard> {
  bool _busy = false;

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      final verification = await ref
          .read(trainingRepositoryProvider)
          .requestVerification(widget.log.id);
      ref.invalidate(diveLogVerificationProvider(widget.log.id));
      if (!mounted) return;
      await showVerificationQrSheet(context, verification);
    } catch (e) {
      _snack('Could not submit: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resubmit(DiveLogVerification verification) async {
    setState(() => _busy = true);
    try {
      await ref.read(trainingRepositoryProvider).resubmit(verification.token);
      ref.invalidate(diveLogVerificationProvider(widget.log.id));
    } catch (e) {
      _snack('Could not resubmit: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final v = widget.verification;
    final dateFormat = DateFormat.yMMMd();

    final (label, colour, body) = switch (v?.status) {
      null => (
          'NOT SUBMITTED',
          ink3On(context),
          'Send this dive to an instructor to have it verified.',
        ),
      VerificationStatus.pending => (
          'PENDING',
          AppColors.signal,
          'Waiting for an instructor to scan your code.',
        ),
      VerificationStatus.resubmit => (
          'RESUBMIT',
          AppColors.signal,
          v!.note?.isNotEmpty == true
              ? v.note!
              : 'Your instructor asked you to send this dive again.',
        ),
      VerificationStatus.verified => (
          'VERIFIED',
          AppColors.data,
          'Verified by ${v!.verifierName ?? 'an instructor'}'
              '${v.verifiedAt != null ? ' · ${dateFormat.format(v.verifiedAt!)}' : ''}'
              '${v.instructorNumber != null ? ' · #${v.instructorNumber}' : ''}',
        ),
    };

    final canShowCode = v != null && v.status != VerificationStatus.verified;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      radius: AppRadius.lg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                switch (v?.status) {
                  VerificationStatus.verified => Icons.verified_outlined,
                  VerificationStatus.pending => Icons.hourglass_top,
                  VerificationStatus.resubmit => Icons.replay_outlined,
                  null => Icons.verified_user_outlined,
                },
                size: 18,
                color: colour,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                label,
                style: text.labelMedium?.copyWith(
                  color: colour,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(body, style: text.bodySmall?.copyWith(color: ink2On(context))),
          const SizedBox(height: AppSpacing.md),
          if (v == null)
            AppCta(
              label: 'Submit for verification',
              icon: Icons.send_outlined,
              enabled: !_busy,
              onTap: _submit,
            )
          else
            Row(
              children: [
                if (canShowCode)
                  Expanded(
                    child: AppGhostButton(
                      label: 'Show code',
                      icon: Icons.qr_code_2,
                      onTap: _busy
                          ? null
                          : () => showVerificationQrSheet(context, v),
                    ),
                  ),
                if (v.status == VerificationStatus.resubmit) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppCta(
                      label: 'Resubmit',
                      enabled: !_busy,
                      onTap: () => _resubmit(v),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

/// The code the instructor scans. The token is random and unguessable, so
/// showing it to the instructor is what grants them the review.
Future<void> showVerificationQrSheet(
  BuildContext context,
  DiveLogVerification verification,
) {
  return showSpringBottomSheet<void>(
    context: context,
    builder: (_) => _VerificationQrSheet(verification: verification),
  );
}

class _VerificationQrSheet extends StatelessWidget {
  const _VerificationQrSheet({required this.verification});

  final DiveLogVerification verification;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'DIVE VERIFICATION',
              style: text.labelMedium?.copyWith(
                color: ink3On(context),
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.chartPanel,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.chartRule),
              ),
              child: Column(
                children: [
                  // Always black-on-white: nothing scans a themed QR.
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    color: Colors.white,
                    child: QrImageView(
                      data: verification.token,
                      size: 200,
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: Colors.black,
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: Colors.black,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    verification.token,
                    textAlign: TextAlign.center,
                    style: text.labelSmall?.copyWith(
                      color: AppColors.chartInk3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Show this to your instructor. They open Profile ? Verify a '
              'dive and scan it.',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: ink2On(context)),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () => SharePlus.instance.share(
                  ShareParams(
                    text: 'Benthyo dive verification code: '
                        '${verification.token}',
                  ),
                ),
                icon: const Icon(Icons.share_outlined, size: 18),
                label: const Text('Share the code'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
