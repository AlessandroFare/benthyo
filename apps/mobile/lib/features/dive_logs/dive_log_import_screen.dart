import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_x.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/utils/num_x.dart';
import '../../core/widgets/ui_kit.dart';
import 'import/import_parsers.dart';
import 'dive_logs_providers.dart';

/// A file source the diver can import from. The label matches what the diver
/// exports from, so they know which file to pick.
class _ImportSource {
  const _ImportSource({
    required this.id,
    required this.name,
    required this.hint,
    required this.extensions,
    required this.icon,
  });

  final String id;
  final String name;
  final String hint;
  final List<String> extensions;
  final IconData icon;
}

const _sources = <_ImportSource>[
  _ImportSource(
    id: 'uddf',
    name: 'UDDF / UDCF file',
    hint: 'Subsurface, Shearwater, DivingLog, MacDive',
    extensions: ['uddf', 'udcf', 'xml'],
    icon: Icons.description_outlined,
  ),
  _ImportSource(
    id: 'subsurface',
    name: 'Subsurface',
    hint: 'Divelog > Export > UDDF',
    extensions: ['uddf', 'xml'],
    icon: Icons.download_outlined,
  ),
  _ImportSource(
    id: 'suunto',
    name: 'Suunto',
    hint: 'Suunto app export (UDDF or CSV)',
    extensions: ['uddf', 'csv', 'xml'],
    icon: Icons.watch_outlined,
  ),
  _ImportSource(
    id: 'garmin',
    name: 'Garmin',
    hint: 'Garmin Connect CSV export',
    extensions: ['csv'],
    icon: Icons.timeline_outlined,
  ),
  _ImportSource(
    id: 'divelogs',
    name: 'Divelogs.de',
    hint: 'Divelogs.de UDDF download',
    extensions: ['uddf', 'xml'],
    icon: Icons.cloud_download_outlined,
  ),
  _ImportSource(
    id: 'scubaspot',
    name: 'Scubaspot',
    hint: 'Scubaspot CSV export',
    extensions: ['csv'],
    icon: Icons.table_chart_outlined,
  ),
];

class DiveLogImportScreen extends ConsumerStatefulWidget {
  const DiveLogImportScreen({super.key});

  @override
  ConsumerState<DiveLogImportScreen> createState() =>
      _DiveLogImportScreenState();
}

class _DiveLogImportScreenState extends ConsumerState<DiveLogImportScreen> {
  bool _busy = false;
  String? _fileName;
  List<ParsedDive>? _parsed;
  String? _error;
  String? _result;

  Future<void> _pick(_ImportSource source) async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: source.extensions,
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;

    final file = picked.files.single;
    final bytes = file.bytes;
    if (bytes == null) {
      setState(() => _error = 'Could not read the file.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _result = null;
      _fileName = file.name;
      _parsed = null;
    });

    try {
      final text = utf8.decode(bytes, allowMalformed: true);
      final dives = parseDiveFile(text);
      setState(() => _parsed = dives);
    } on ImportParseException catch (e) {
      setState(() {
        _error = e.message;
        _parsed = null;
      });
    } catch (e) {
      setState(() {
        _error = 'Could not read this file: $e';
        _parsed = null;
      });
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final dives = _parsed;
    final user = ref.read(currentUserProvider);
    if (dives == null || dives.isEmpty) return;
    if (user == null) {
      setState(() => _error = 'Sign in to import dives.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    final repo = ref.read(diveLogsRepositoryProvider);
    final client = ref.read(supabaseClientProvider);
    final isOnline = await ref.read(isOnlineProvider.future);
    var imported = 0;
    var skipped = 0;
    var duplicates = 0;

    // Fingerprints already in the logbook: a second import of the same file
    // is a no-op instead of doubling every dive.
    final existing = <String>{};
    try {
      final rows = await client
          .from('dive_logs')
          .select('import_fingerprint')
          .eq('user_id', user.id)
          .not('import_fingerprint', 'is', null);
      for (final row in (rows as List).cast<Map<String, dynamic>>()) {
        existing.add(row['import_fingerprint'] as String);
      }
    } catch (_) {
      // Offline or older schema: fall back to the unique index at insert.
    }

    for (final dive in dives) {
      final fingerprint = importFingerprint(dive);
      if (existing.contains(fingerprint)) {
        duplicates++;
        continue;
      }
      existing.add(fingerprint);
      var siteId = await _resolveSite(client, dive.siteName);
      final notes = [
        'Imported from ${_fileName ?? 'file'}',
        if (dive.notes != null) dive.notes!,
      ].join(' · ');
      try {
        await repo.create(
          userId: user.id,
          isOnline: isOnline,
          input: DiveLogCreateInput(
            diveDate: dive.diveDate,
            maxDepthM: dive.maxDepthM,
            durationMin: dive.durationMin,
            diveSiteId: siteId,
            avgDepthM: dive.avgDepthM,
            waterTempBottomC: dive.waterTempBottomC,
            buddyName: dive.buddyName,
            notes: notes,
            profileSamples: dive.profileSamples,
            importFingerprint: fingerprint,
            importSource: _fileName,
          ),
        );
        imported++;
      } catch (_) {
        skipped++;
      }
    }

    ref.invalidate(diveLogsProvider);
    setState(() {
      _busy = false;
      _parsed = null;
      _fileName = null;
      _result = imported == 0
          ? (duplicates > 0
              ? 'Nothing new. $duplicates dive(s) were already in your logbook.'
              : 'Nothing imported. $skipped dive(s) could not be read.')
          : 'Imported $imported dive(s)'
              '${duplicates > 0 ? ' · $duplicates already logged' : ''}'
              '${skipped > 0 ? ' · $skipped skipped' : ''}';
    });
  }

  /// Best-effort: match the file's site name to a Benthyo site. A miss just
  /// leaves the dive site-less; the name stays in the notes.
  Future<String?> _resolveSite(dynamic client, String? name) async {
    if (name == null || name.trim().isEmpty) return null;
    try {
      final row = await client
          .from('dive_sites')
          .select('id')
          .ilike('name', name.trim())
          .limit(1)
          .maybeSingle();
      return row?['id'] as String?;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _parsed;
    return Scaffold(
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          MediaQuery.paddingOf(context).top + 16,
          16,
          BottomPadding.of(context, minimum: AppSpacing.xl),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _intro(context),
            const SizedBox(height: AppSpacing.lg),
            if (parsed != null) ...[
              _preview(context, parsed),
              const SizedBox(height: AppSpacing.md),
              AppCta(
                enabled: !_busy,
                onTap: _import,
                label: 'Import ${parsed.length} '
                    'dive${parsed.length == 1 ? '' : 's'}',
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: _busy ? null : () => setState(() => _parsed = null),
                child: const Text('Choose a different file'),
              ),
            ] else ...[
              for (final source in _sources) ...[
                _sourceTile(context, source),
                const SizedBox(height: AppSpacing.sm),
              ],
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: AppSpacing.md),
                  child: Center(child: _Spinner()),
                ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              _notice(context, _error!, isError: true),
            ],
            if (_result != null) ...[
              const SizedBox(height: AppSpacing.md),
              _notice(context, _result!, isError: false),
              const SizedBox(height: AppSpacing.sm),
              AppCta(
                label: 'View logbook',
                deep: true,
                onTap: () => context.go('/dive-logs'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _intro(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppIconButton(
          icon: Icons.arrow_back,
          tooltip: 'Back',
          onTap: () =>
              context.canPop() ? context.pop() : context.go('/dive-logs'),
        ),
        const SizedBox(height: 14),
        const Kicker('Logbook'),
        const SizedBox(height: 8),
        Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.water,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.file_download_outlined,
                size: 26,
                color: AppColors.deep,
              ),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Text(
                'Import dives',
                style: TextStyle(
                  fontFamily: 'Barlow Condensed',
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  height: 1.02,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Export the file from your dive computer app, then pick the source '
          'below. Benthyo reads UDDF/UDCF and CSV and keeps the depth and '
          'temperature profile.',
          style: TextStyle(
            fontFamily: 'Barlow',
            fontSize: 14,
            height: 1.5,
            color: ink2On(context),
          ),
        ),
      ],
    );
  }

  Widget _sourceTile(BuildContext context, _ImportSource source) {
    return AppCard(
      onTap: _busy ? null : () => _pick(source),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.water,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(source.icon, size: 21, color: AppColors.deep),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  source.name,
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: inkOn(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  source.hint,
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
          Kicker(
            source.extensions.map((e) => '.$e').toSet().join(' '),
            color: ink3On(context),
            fontSize: 9.5,
          ),
        ],
      ),
    );
  }

  Widget _preview(BuildContext context, List<ParsedDive> dives) {
    final languageCode = Localizations.localeOf(context).languageCode;
    final sorted = [...dives]..sort((a, b) => a.diveDate.compareTo(b.diveDate));
    final first = sorted.first.diveDate.formattedDate(languageCode);
    final last = sorted.last.diveDate.formattedDate(languageCode);
    final withProfile = dives.where((d) => d.profileSamples.length >= 2).length;

    return AppCard(
      color: insetOn(context),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle_outline,
                  size: 18, color: AppColors.deep,),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '${dives.length.humanizedCount()} dive${dives.length == 1 ? '' : 's'} found',
                  style: const TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            _fileName ?? '',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 12,
              color: ink2On(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            first == last ? first : '$first - $last',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 12.5,
              color: ink2On(context),
            ),
          ),
          if (withProfile > 0) ...[
            const SizedBox(height: 2),
            Text(
              '$withProfile with a depth/temperature profile',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 12.5,
                color: ink2On(context),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _notice(BuildContext context, String message, {required bool isError}) {
    return AppCard(
      color: isError ? AppColors.errBg : AppColors.okBg,
      child: Text(
        message,
        style: TextStyle(
          fontFamily: 'Barlow',
          fontSize: 13,
          height: 1.4,
          color: isError ? AppColors.err : AppColors.ok,
        ),
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 18,
      height: 18,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
  }
}
