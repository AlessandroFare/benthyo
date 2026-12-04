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
import '../../core/widgets/bottom_padding.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/utils/num_x.dart';
import '../../core/widgets/app_scaffold.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/species_thumb.dart';
import '../../core/widgets/video_player_screen.dart';
import '../../core/widgets/wheel_picker_sheet.dart';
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

    return AppScaffold(
      title: 'Dive Log',
      actions: [
        logAsync.when(
          data: (log) => log == null
              ? const SizedBox.shrink()
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Share dive',
                      icon: const Icon(Icons.ios_share),
                      onPressed: () => _shareDive(context, ref, log),
                    ),
                    // Edit, export and delete belong to the diver who wrote
                    // the log; a shared public log shows the dive alone.
                    if (me != null && log.userId == me.id) ...[
                      IconButton(
                        tooltip: 'Edit dive log',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () =>
                            context.push('/dive-logs/${log.id}/edit'),
                      ),
                      IconButton(
                        tooltip: 'Export dive log',
                        icon: const Icon(Icons.upload_file_outlined),
                        onPressed: () => _showExportSheet(context, ref, log),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'More actions',
                        onSelected: (value) {
                          if (value == 'delete') {
                            _confirmDelete(context, ref, log);
                          }
                          if (value == 'send') {
                            _sendToBuddy(context, ref, log);
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'send',
                            child: Text('Send to a buddy'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete dive'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
          loading: () => const SizedBox.shrink(),
          error: (_, __) => const SizedBox.shrink(),
        ),
      ],
      body: AsyncValueWidget(
        value: logAsync,
        data: (log) {
          if (log == null) {
            return const Center(child: Text('Dive log not found'));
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
          return ListView(
            padding: EdgeInsets.only(
        bottom: BottomPadding.of(context, minimum: AppSpacing.xl),
      ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            log.diveDate.formattedDateTime(languageCode),
                            style: textTheme.displaySmall,
                          ),
                          if (site != null)
                            Padding(
                              padding:
                                  const EdgeInsets.only(top: AppSpacing.xs),
                              child: Text(
                                site.name,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: ink2On(context),
                                ),
                              ),
                            ),
                          if (log.diveNumber != null)
                            Text(
                              'DIVE #${log.diveNumber}',
                              style: textTheme.labelMedium?.copyWith(
                                color: ink3On(context),
                                letterSpacing: 1.2,
                              ),
                            ),
                          if (log.loggedByOperatorId != null)
                            Padding(
                              padding:
                                  const EdgeInsets.only(top: AppSpacing.xs),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.edit_note,
                                    size: 14,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Entered by the centre',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: ink3On(context),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else if (log.verifiedAt != null)
                            Padding(
                              padding:
                                  const EdgeInsets.only(top: AppSpacing.xs),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.verified,
                                    size: 14,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Verified by the centre',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: ink3On(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${units.displayDepth(log.maxDepthM)}',
                          style: textTheme.displayLarge,
                        ),
                        Text(
                          units.isMetric ? 'M MAX' : 'FT MAX',
                          style: textTheme.labelSmall?.copyWith(
                            color: ink3On(context),
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Container(height: 1, color: AppColors.rule),
              ),
              if (log.profileSamples.length >= 2)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    0,
                  ),
                  child: DiveProfileChart(
                    samples: log.profileSamples
                        .map(DiveProfileSample.fromJson)
                        .toList(),
                    units: units,
                    pins: _pinsFor(log),
                    onTapPin: (pin) => showDiveMedia(context, pin.url),
                  ),
                ),
              _MediaSection(log: log),
              _MarineLifeSection(log: log),
              const SectionHeader(title: 'Dive'),
              _DetailRow('Type', log.diveType.label),
              if (log.logKind == LogKind.training)
                const _DetailRow('Log', 'Training'),
              if (diveCenter != null)
                _DetailRow('Dive center', diveCenter.name),
              if (log.waterEntry != null)
                _DetailRow('Water entry', log.waterEntry!.label),
              if (log.entryTime != null)
                _DetailRow('Entry', _hm(log.entryTime!)),
              if (log.exitTime != null) _DetailRow('Exit', _hm(log.exitTime!)),
              if (log.entryLat != null && log.entryLng != null)
                _DetailRow(
                  'Entry GPS',
                  '${log.entryLat!.toStringAsFixed(5)}, '
                      '${log.entryLng!.toStringAsFixed(5)}',
                ),
              if (log.exitLat != null && log.exitLng != null)
                _DetailRow(
                  'Exit GPS',
                  '${log.exitLat!.toStringAsFixed(5)}, '
                      '${log.exitLng!.toStringAsFixed(5)}',
                ),
              if (log.avgDepthM != null)
                _DetailRow('Avg depth', units.depth(log.avgDepthM!)),
              _DetailRow('Duration', '${log.durationMin} min'),
              if (log.diveType == DiveType.scuba) ...[
                _DetailRow('Gas mix', log.gasMix.label),
                if (log.tankSizeL != null)
                  _DetailRow('Tank', units.volume(log.tankSizeL!)),
                if (log.cylinderMaterial != null)
                  _DetailRow('Cylinder', log.cylinderMaterial!.label),
                if (log.o2Pct != null)
                  _DetailRow('Oxygen', '${log.o2Pct}%'),
                if (log.n2Pct != null)
                  _DetailRow('Nitrogen', '${log.n2Pct}%'),
                if (log.hePct != null) _DetailRow('Helium', '${log.hePct}%'),
              ],
              _TrainingSection(log: log),
              const SectionHeader(title: 'Conditions'),
              if (log.waterType != null)
                _DetailRow('Water type', log.waterType!.label),
              if (log.bodyOfWater != null)
                _DetailRow('Body of water', log.bodyOfWater!.label),
              if (log.visibilityM != null)
                _DetailRow('Visibility', units.depth(log.visibilityM!)),
              if (log.currentStrength != null)
                _DetailRow('Current', log.currentStrength!.label),
              if (log.surgeStrength != null)
                _DetailRow('Surge', log.surgeStrength!.label),
              if (log.waterTempSurfaceC != null)
                _DetailRow(
                  'Surface temp',
                  units.temperature(log.waterTempSurfaceC!),
                ),
              if (log.waterTempBottomC != null)
                _DetailRow(
                  'Bottom temp',
                  units.temperature(log.waterTempBottomC!),
                ),
              if (log.diveType == DiveType.scuba) ...[
                if (log.tankStartBar != null)
                  _DetailRow(
                    'Start pressure',
                    units.pressure(log.tankStartBar!),
                  ),
                if (log.tankEndBar != null)
                  _DetailRow('End pressure', units.pressure(log.tankEndBar!)),
                if (sac != null) _DetailRow('SAC / RMV', units.sac(sac)),
              ],
              if (log.sky != null ||
                  log.airTempC != null ||
                  log.windStrength != null ||
                  log.swellM != null)
                const SectionHeader(title: 'Weather'),
              if (log.sky != null) _DetailRow('Sky', log.sky!.label),
              if (log.airTempC != null)
                _DetailRow('Air temp', units.temperature(log.airTempC!)),
              if (log.windStrength != null)
                _DetailRow('Wind', log.windStrength!.label),
              if (log.swellM != null)
                _DetailRow('Swell', units.waveHeight(log.swellM!)),
              if (log.suitType != null ||
                  log.weightKg != null ||
                  log.weightFeel != null ||
                  gearNames.isNotEmpty)
                const SectionHeader(title: 'Exposure & gear'),
              if (log.suitType != null)
                _DetailRow('Suit', log.suitType!.label),
              if (log.weightKg != null)
                _DetailRow('Weight', units.weight(log.weightKg!)),
              if (log.weightFeel != null)
                _DetailRow('Weight feel', log.weightFeel!.label),
              if (gearNames.isNotEmpty)
                _DetailRow('Gear', gearNames.join(', ')),
              if (log.buddyName != null || log.rating != null)
                const SectionHeader(title: 'Buddy & rating'),
              if (log.buddyName != null) _DetailRow('Buddy', log.buddyName!),
              if (log.rating != null) _DetailRow('Rating', '${log.rating}/5'),
              if (log.syncedAt == null) const _PendingSyncNotice(),
              if (log.notes != null) ...[
                const SectionHeader(title: 'Notes'),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: Text(
                    log.notes!,
                    style: textTheme.bodyMedium?.copyWith(height: 1.5),
                  ),
                ),
              ],
            ],
          );
        },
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
  SharePlus.instance.share(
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
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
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
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete this dive?'),
      content: const Text(
        'The log is removed from your logbook. This cannot be undone.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete'),
        ),
      ],
    ),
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
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/dive-logs');
    }
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not delete the dive: $error')),
    );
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

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 4,
      ),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.rule)),
      ),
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
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.right,
            ),
          ),
        ],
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
    final imageUrl = sighting.speciesImageUrl;
    final title = sighting.speciesName ?? sighting.speciesScientificName ?? 'Species';
    final (confidenceLabel, color) =
        switch (sighting.confidenceLevel) {
      ConfidenceLevel.certain => ('CERTAIN', AppColors.deep),
      ConfidenceLevel.likely => ('LIKELY', AppColors.deep),
      ConfidenceLevel.uncertain => ('UNCERTAIN', ink3On(context)),
    };
    final verified = sighting.verifiedBy != null;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.rule)),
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
                      // R2 has no CORS headers yet, so web needs the <img>
                      // fallback rather than a CanvasKit fetch.
                      placeholder: (_, __) =>
                          SpeciesThumb(width: 48, height: 48, variant: variant),
                      errorWidget: (_, __, ___) =>
                          SpeciesThumb(width: 48, height: 48, variant: variant),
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
        ],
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
                      color: AppColors.deep,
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
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: child,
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add photos: $error')),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add the video: $error')),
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
                    onLongPress: isVideoUrl(urls[i])
                        ? null
                        : () => _placeOnProfile(i),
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
        _ => placed == null
            ? 'Place on the profile'
            : 'Move from minute $placed',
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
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

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.raised,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.rule),
      ),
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
            SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton.icon(
                onPressed: _busy ? null : _submit,
                icon: const Icon(Icons.send_outlined, size: 18),
                label: const Text('Submit for verification'),
              ),
            )
          else
            Row(
              children: [
                if (canShowCode)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => showVerificationQrSheet(context, v),
                      icon: const Icon(Icons.qr_code_2, size: 18),
                      label: const Text('Show code'),
                    ),
                  ),
                if (v.status == VerificationStatus.resubmit) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy ? null : () => _resubmit(v),
                      child: const Text('Resubmit'),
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
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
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
              'Show this to your instructor. They open Profile → Verify a '
              'dive and scan it.',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: ink2On(context)),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              height: 44,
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
