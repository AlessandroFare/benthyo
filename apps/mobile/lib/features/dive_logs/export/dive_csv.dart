import 'package:intl/intl.dart';

import '../../../core/models/dive_log.dart';
import '../../../core/models/enums.dart';

// ---------------------------------------------------------------------------
// CSV
// One row per dive in metric units. Headers keep the words the importer
// matches on, so a Benthyo export imports back into Benthyo unchanged.
// ---------------------------------------------------------------------------
const diveCsvColumns = [
  'Date',
  'Dive number',
  'Site',
  'Type',
  'Max depth (m)',
  'Avg depth (m)',
  'Duration (min)',
  'Temperature (\u00b0C)',
  'Visibility (m)',
  'Current',
  'Tank start (bar)',
  'Tank end (bar)',
  'Tank size (l)',
  'Gas mix',
  'Suit',
  'Weight (kg)',
  'Air temp (\u00b0C)',
  'Sky',
  'Wind',
  'Swell (m)',
  'Buddy',
  'Rating',
  'Notes',
];

String buildDiveLogCsv(
  Iterable<DiveLog> logs, {
  Map<String, String> siteNames = const {},
}) {
  final buf = StringBuffer();
  buf.writeln(diveCsvColumns.join(','));
  for (final log in logs) {
    String round0(num? v) => v == null ? '' : v.round().toString();
    String fixed1(num? v) => v == null ? '' : v.toStringAsFixed(1);
    buf.writeln(
      [
        _isoDate(log.diveDate),
        log.diveNumber?.toString() ?? '',
        siteNames[log.diveSiteId] ?? '',
        log.diveType.label,
        log.maxDepthM.toStringAsFixed(1),
        fixed1(log.avgDepthM),
        log.durationMin.toString(),
        fixed1(log.waterTempBottomC),
        round0(log.visibilityM),
        log.currentStrength?.label ?? '',
        round0(log.tankStartBar),
        round0(log.tankEndBar),
        round0(log.tankSizeL),
        log.gasMix.label,
        log.suitType?.label ?? '',
        fixed1(log.weightKg),
        fixed1(log.airTempC),
        log.sky?.label ?? '',
        log.windStrength?.label ?? '',
        fixed1(log.swellM),
        log.buddyName ?? '',
        log.rating?.toString() ?? '',
        // Embedded newlines would break the row on re-import.
        (log.notes ?? '').replaceAll(RegExp(r'\r?\n'), ' '),
      ].map(_csvField).join(','),
    );
  }
  return buf.toString();
}

/// Quotes a field when it could be read as a delimiter, a quote or a newline.
String _csvField(String value) {
  if (value.isEmpty) return '';
  if (value.contains(RegExp(r'[",;\r\n]'))) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

String _isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
