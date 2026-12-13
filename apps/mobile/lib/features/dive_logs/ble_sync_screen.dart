import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui_kit.dart';
import 'ble/ble_dive_sync_service.dart';
import 'ble/dive_computer_catalog.dart';

final bleDevicesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final token =
      ref.watch(supabaseClientProvider).auth.currentSession?.accessToken;
  if (token == null) return [];

  final res = await http.get(
    Uri.parse('${ApiConfig.baseUrl}/dive-computers'),
    headers: {'Authorization': 'Bearer $token'},
  );
  if (res.statusCode != 200) {
    throw Exception('Failed to load dive computers (${res.statusCode})');
  }
  final body = jsonDecode(res.body);
  return body is List
      ? body.cast<Map<String, dynamic>>()
      : ((body as Map<String, dynamic>)['data'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
});

class BleSyncScreen extends ConsumerStatefulWidget {
  const BleSyncScreen({super.key});

  @override
  ConsumerState<BleSyncScreen> createState() => _BleSyncScreenState();
}

class _BleSyncScreenState extends ConsumerState<BleSyncScreen> {
  bool _scanning = false;
  List<ScanResult> _scanResults = [];
  String? _status;

  Future<void> _scan() async {
    if (kIsWeb) {
      setState(() => _status = 'BLE scan is not available on web');
      return;
    }

    setState(() {
      _scanning = true;
      _status = 'Scanning for dive computers…';
      _scanResults = [];
    });

    try {
      if (await FlutterBluePlus.isSupported == false) {
        setState(() => _status = 'BLE not supported on this device');
        return;
      }

      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 8));
      await Future<void>.delayed(const Duration(seconds: 8));
      await FlutterBluePlus.stopScan();

      final results = FlutterBluePlus.lastScanResults;
      setState(() {
        _scanResults = results;
        _status = '${results.length} device(s) found';
      });
    } catch (e) {
      setState(() => _status = 'Scan failed: $e');
    } finally {
      setState(() => _scanning = false);
    }
  }

  Future<void> _registerDevice(ScanResult result) async {
    final token =
        ref.read(supabaseClientProvider).auth.currentSession?.accessToken;
    if (token == null) return;

    final device = result.device;
    await http.post(
      Uri.parse('${ApiConfig.baseUrl}/dive-computers/register'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'device_name': device.platformName.isNotEmpty
            ? device.platformName
            : device.remoteId.str,
        'device_uuid': device.remoteId.str,
        'manufacturer': result.advertisementData.manufacturerData.isNotEmpty
            ? result.advertisementData.manufacturerData.keys.first.toString()
            : null,
      }),
    );
    ref.invalidate(bleDevicesProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Device registered')),
      );
    }
  }

  Future<void> _syncDevice(String deviceUuid) async {
    final token =
        ref.read(supabaseClientProvider).auth.currentSession?.accessToken;
    if (token == null) return;

    setState(() => _status = 'Connecting to dive computer…');

    try {
      final result = await BleDiveSyncService().syncDevice(
        deviceUuid: deviceUuid,
        accessToken: token,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Imported ${result.imported} dive(s) from ${result.manufacturer ?? 'device'}'
              '${result.skipped > 0 ? ' (${result.skipped} skipped)' : ''}',
            ),
          ),
        );
        setState(() => _status = 'Sync complete');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _status = 'Sync failed: $e');
        AppMessenger.error(
          context,
          'Sync failed. Check the computer is nearby and try again.',
        );
      }
    }
    ref.invalidate(bleDevicesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final devicesAsync = ref.watch(bleDevicesProvider);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          MediaQuery.paddingOf(context).top + 12,
          16,
          AppSpacing.xl,
        ),
        children: [
          PageHeader(
            kicker: 'Dive computer',
            title: 'BLE sync',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/dive-logs'),
          ).enter(context),
          const SizedBox(height: 16),
          Text(
            'Pair one of the $supportedDiveComputerCount dive computers in '
            'the catalogue and sync over Bluetooth. Every other computer '
            'comes in through a UDDF or CSV export — pick it below to see '
            'which.',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 14,
              height: 1.45,
              color: ink2On(context),
            ),
          ),
          const SizedBox(height: 16),
          AppCta(
            label: 'Scan for devices',
            enabled: !_scanning,
            onTap: _scan,
            child: _scanning
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.onSignal,
                    ),
                  )
                : null,
          ),
          if (_status != null) ...[
            const SizedBox(height: 10),
            AppCard(
              color: insetOn(context),
              child: Text(
                _status!,
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 13,
                  height: 1.4,
                  color: inkOn(context),
                ),
              ),
            ),
          ],
          if (_scanResults.isNotEmpty) ...[
            const SizedBox(height: 22),
            const SectionTitle('Nearby devices'),
            const SizedBox(height: 10),
            for (final r in _scanResults)
              _BleRow(
                icon: Icons.watch_outlined,
                title: matchDiveComputer(r.device.platformName)?.label ??
                    (r.device.platformName.isNotEmpty
                        ? r.device.platformName
                        : r.device.remoteId.str),
                subtitle: matchDiveComputer(r.device.platformName)?.path.hint ??
                    'Not in the catalogue — import a file instead',
                actionLabel:
                    matchDiveComputer(r.device.platformName)?.path ==
                            ComputerPath.inApp
                        ? 'Pair'
                        : 'Import',
                onPressed: matchDiveComputer(r.device.platformName)?.path ==
                        ComputerPath.inApp
                    ? () => _registerDevice(r)
                    : () => context.push('/dive-logs/import'),
              ),
          ],
          const SizedBox(height: 22),
          const SectionTitle('Paired devices'),
          const SizedBox(height: 10),
          devicesAsync.when(
            data: (devices) {
              if (devices.isEmpty) {
                return Text(
                  'No paired devices yet.',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 13,
                    color: ink2On(context),
                  ),
                );
              }
              return Column(
                children: [
                  for (final d in devices)
                    _BleRow(
                      icon: Icons.scuba_diving,
                      title: matchDiveComputer(d['device_name'] as String? ?? '')
                              ?.label ??
                          (d['device_name'] as String? ?? 'Device'),
                      subtitle: _lastSyncLabel(d, languageCode),
                      actionLabel: 'Sync',
                      onPressed: () =>
                          _syncDevice(d['device_uuid'] as String),
                    ),
                ],
              );
            },
            loading: () => const LinearProgressIndicator(minHeight: 2),
            error: (_, __) => Text(
              'Could not load devices',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 13,
                color: errOn(context),
              ),
            ),
          ),
          const SizedBox(height: 22),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: AppSpacing.sm),
            title: Text(
              'Supported computers ($supportedDiveComputerCount)',
              style: textTheme.titleSmall,
            ),
            subtitle: Text(
              'Every model below reaches the logbook — in app over '
              'Bluetooth, or through its maker\'s export.',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            children: [
              for (final group in diveComputerGroups)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${group.brand} ',
                                style: textTheme.labelLarge,
                              ),
                              TextSpan(
                                text: group.models.join(' · '),
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      _PathBadge(path: group.path),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The route a computer group takes, as a small pill.
class _PathBadge extends StatelessWidget {
  const _PathBadge({required this.path});

  final ComputerPath path;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final inApp = path == ComputerPath.inApp;
    return Tooltip(
      message: path.hint,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: inApp ? scheme.secondaryContainer : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Text(
          path.label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: inApp
                    ? scheme.onSecondaryContainer
                    : scheme.onSurfaceVariant,
              ),
        ),
      ),
    );
  }
}

String _lastSyncLabel(Map<String, dynamic> device, String languageCode) {
  final raw = device['last_sync_at'] as String?;
  final parsed = raw == null ? null : DateTime.tryParse(raw);
  return parsed == null
      ? 'Never synced'
      : 'Last sync ${parsed.toLocal().formattedDateTime(languageCode)}';
}

class _BleRow extends StatelessWidget {
  const _BleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.water,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, size: 20, color: AppColors.deep),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: inkOn(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12,
                      color: ink2On(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AppChip(
              label: actionLabel,
              leading: const Icon(Icons.sync, size: 14, color: AppColors.deep),
              onTap: onPressed,
            ),
          ],
        ),
      ),
    );
  }
}
