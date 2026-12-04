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
import '../../core/widgets/app_scaffold.dart';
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
    return AppScaffold(
      title: 'Import dives',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md).copyWith(
          bottom: BottomPadding.of(context, minimum: AppSpacing.md),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _intro(context),
            const SizedBox(height: AppSpacing.lg),
            if (parsed != null) ...[
              _preview(context, parsed),
              const SizedBox(height: AppSpacing.md),
              FilledButton.icon(
                onPressed: _busy ? null : _import,
                icon: _busy
                    ? const _Spinner()
                    : const Icon(Icons.check),
                label: Text(
                  'Import ${parsed.length} dive${parsed.length == 1 ? '' : 's'}',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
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
              FilledButton(
                onPressed: () => context.go('/dive-logs'),
                child: const Text('View logbook'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.deep.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: scheme.outline),
              ),
              child: const Icon(
                Icons.file_download_outlined,
                size: 26,
                color: AppColors.deep,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                'Bring your logbook across',
                style: textTheme.titleLarge,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Export the file from your dive computer app, then pick the source '
          'below. Benthyo reads UDDF/UDCF and CSV and keeps the depth and '
          'temperature profile.',
          style: textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _sourceTile(BuildContext context, _ImportSource source) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: _busy ? null : () => _pick(source),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.sm + 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: scheme.outline),
          ),
          child: Row(
            children: [
              Icon(source.icon, size: 22, color: AppColors.deep),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(source.name, style: textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      source.hint,
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                source.extensions
                    .map((e) => '.$e')
                    .toSet()
                    .join(' '),
                style: textTheme.labelSmall?.copyWith(color: ink3On(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preview(BuildContext context, List<ParsedDive> dives) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final languageCode = Localizations.localeOf(context).languageCode;
    final sorted = [...dives]..sort((a, b) => a.diveDate.compareTo(b.diveDate));
    final first = sorted.first.diveDate.formattedDate(languageCode);
    final last = sorted.last.diveDate.formattedDate(languageCode);
    final withProfile = dives.where((d) => d.profileSamples.length >= 2).length;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: scheme.outline),
      ),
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
                  style: textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            _fileName ?? '',
            style: textTheme.labelSmall?.copyWith(
              color: scheme.onSecondaryContainer,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            first == last ? first : '$first - $last',
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSecondaryContainer,
            ),
          ),
          if (withProfile > 0) ...[
            const SizedBox(height: 2),
            Text(
              '$withProfile with a depth/temperature profile',
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSecondaryContainer,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _notice(BuildContext context, String message, {required bool isError}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: isError ? scheme.errorContainer : scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(
          color: isError
              ? scheme.error.withValues(alpha: 0.4)
              : scheme.outline,
        ),
      ),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: isError
                  ? scheme.onErrorContainer
                  : scheme.onSecondaryContainer,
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
