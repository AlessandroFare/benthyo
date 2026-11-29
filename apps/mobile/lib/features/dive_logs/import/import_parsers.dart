/// Turn a diver's exported file into Benthyo dive logs.
///
/// Two families, both pure functions so they unit-test without a device file
/// picker:
///  - UDDF/UDCF XML (Subsurface, Suunto, Shearwater, Divelogs.de, DivingLog)
///  - delimited CSV with a header row (Garmin, Suunto app, Scubaspot, any export)
///
/// These run on the device so the import works with no API in the loop.
library;

/// One dive found in a file, in the shape `DiveLogCreateInput` wants.
class ParsedDive {
  const ParsedDive({
    required this.diveDate,
    required this.maxDepthM,
    required this.durationMin,
    this.siteName,
    this.avgDepthM,
    this.waterTempBottomC,
    this.buddyName,
    this.notes,
    this.profileSamples = const [],
  });

  final DateTime diveDate;
  final double maxDepthM;
  final int durationMin;
  final String? siteName;
  final double? avgDepthM;
  final double? waterTempBottomC;
  final String? buddyName;
  final String? notes;

  /// DB shape: `{t_sec, depth_m, temp_c?}` — what `dive_logs.profile_samples`
  /// holds and what `DiveProfileSample.fromJson` reads back.
  final List<Map<String, dynamic>> profileSamples;
}

class ImportParseException implements Exception {
  const ImportParseException(this.message);
  final String message;
  @override
  String toString() => message;
}

const _maxChars = 2000000;
const _maxDives = 500;
const _maxSamples = 5000;

/// Detects XML vs delimited text and dispatches. Throws when nothing parses.
List<ParsedDive> parseDiveFile(String content) {
  if (content.length > _maxChars) {
    throw const ImportParseException('File is too large to import');
  }
  final head = content.trimLeft();
  if (head.startsWith('<')) return parseUddf(content);
  return parseCsv(content);
}

// ---------------------------------------------------------------------------
// UDDF / UDCF
// ---------------------------------------------------------------------------

String? _textBetween(String xml, String tag) {
  final open = '<$tag';
  final start = xml.indexOf(open);
  if (start == -1) return null;
  final contentStart = xml.indexOf('>', start);
  if (contentStart == -1) return null;
  final close = '</$tag>';
  final end = xml.indexOf(close, contentStart + 1);
  if (end == -1) return null;
  return xml.substring(contentStart + 1, end).trim();
}

List<String> _extractBlocks(String xml, String tag) {
  final blocks = <String>[];
  final open = '<$tag';
  final close = '</$tag>';
  var from = 0;
  while (blocks.length < _maxDives) {
    final start = xml.indexOf(open, from);
    if (start == -1) break;
    final contentStart = xml.indexOf('>', start);
    if (contentStart == -1) break;
    final end = xml.indexOf(close, contentStart + 1);
    if (end == -1) break;
    blocks.add(xml.substring(contentStart + 1, end));
    from = end + close.length;
  }
  return blocks;
}

/// UDDF wraps its samples in `<samples>` and names each `<waypoint>`; UDCF and
/// some exporters put `<sample>` straight in the dive. Read both, scoped to the
/// container so the `<samples>` opening tag is never mistaken for a sample.
List<String> _extractProfileBlocks(String block) {
  final scope = _textBetween(block, 'samples') ?? block;
  return [
    ..._extractBlocks(scope, 'waypoint'),
    ..._extractBlocks(scope, 'sample'),
  ];
}

double? _numeric(String? text) {
  if (text == null) return null;
  final n = double.tryParse(text.replaceAll(',', '.').trim());
  return n != null && n.isFinite ? n : null;
}

/// Parses UDDF/UDCF. Returns the dives plus the generator name when present.
({List<ParsedDive> dives, String? generator}) parseUddfDocument(String xml) {
  if (xml.length > _maxChars) {
    throw const ImportParseException('File is too large to import');
  }
  final generator = _textBetween(xml, 'generator');
  final dives = <ParsedDive>[];

  for (final block in _extractBlocks(xml, 'divesite')) {
    final dive = _parseUddfBlock(block);
    if (dive != null) dives.add(dive);
  }
  if (dives.isEmpty) {
    for (final block in _extractBlocks(xml, 'dive')) {
      final dive = _parseUddfBlock(block);
      if (dive != null) dives.add(dive);
    }
  }
  if (dives.isEmpty) {
    throw const ImportParseException(
      'No dives found in the file. Export UDDF/UDCF from your dive computer app.',
    );
  }
  return (dives: dives, generator: generator);
}

List<ParsedDive> parseUddf(String xml) => parseUddfDocument(xml).dives;

ParsedDive? _parseUddfBlock(String block) {
  final siteName =
      _textBetween(block, 'name') ?? _textBetween(block, 'site');
  final datetime = _textBetween(block, 'datetime') ??
      _textBetween(block, 'date') ??
      _textBetween(block, 'entrytime');
  final diveDate = parseFlexibleDate(datetime);
  if (diveDate == null) return null;

  final maxDepthM = _numeric(_textBetween(block, 'greatestdepth')) ??
      _numeric(_textBetween(block, 'maxdepth')) ??
      _numeric(_textBetween(block, 'depth')) ??
      0;
  final durationSec = _numeric(_textBetween(block, 'duration')) ??
      _numeric(_textBetween(block, 'diveduration')) ??
      0;
  final avgDepthM = _numeric(_textBetween(block, 'averagedepth')) ??
      _numeric(_textBetween(block, 'meandepth'));

  final samples = <Map<String, dynamic>>[];
  for (final sampleXml in _extractProfileBlocks(block)) {
    if (samples.length >= _maxSamples) break;
    final timeSec = _numeric(_textBetween(sampleXml, 'divetime')) ??
        _numeric(_textBetween(sampleXml, 'time'));
    final depthM = _numeric(_textBetween(sampleXml, 'depth')) ??
        _numeric(_textBetween(sampleXml, 'penetration'));
    if (timeSec == null || depthM == null) continue;
    final temp = _numeric(_textBetween(sampleXml, 'temperature'));
    samples.add({
      't_sec': timeSec,
      'depth_m': depthM,
      if (temp != null) 'temp_c': temp,
    });
  }

  // The coldest reading is the bottom temperature; fall back to a declared
  // value, then to the samples.
  final sampleTemps = samples
      .map((s) => s['temp_c'])
      .whereType<num>()
      .map((n) => n.toDouble())
      .toList();
  final waterTempC = _numeric(_textBetween(block, 'lowesttemperature')) ??
      _numeric(_textBetween(block, 'watertemperature')) ??
      (sampleTemps.isEmpty
          ? _numeric(_textBetween(block, 'temperature'))
          : sampleTemps.reduce((a, b) => a < b ? a : b));

  final minutes = (durationSec / 60).round();
  final durationMin = minutes < 1 ? 1 : minutes;

  return ParsedDive(
    diveDate: diveDate,
    maxDepthM: maxDepthM < 0 ? 0 : maxDepthM,
    durationMin: durationMin,
    siteName: siteName,
    avgDepthM: avgDepthM,
    waterTempBottomC: waterTempC,
    profileSamples: samples,
  );
}

// ---------------------------------------------------------------------------
// Delimited CSV / TSV
// ---------------------------------------------------------------------------

List<ParsedDive> parseCsv(String content) {
  final lines = content
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n')
      .where((l) => l.trim().isNotEmpty)
      .toList();
  if (lines.length < 2) {
    throw const ImportParseException(
      'The file has no rows to import. Export a CSV with a header row.',
    );
  }

  final delimiter = _detectDelimiter(lines.first);
  final header = _splitRow(lines.first, delimiter);
  final col = <String, int>{};
  for (var i = 0; i < header.length; i++) {
    col[_norm(header[i])] = i;
  }

  int? find(List<String> names) {
    for (final n in names) {
      final idx = col[n];
      if (idx != null) return idx;
    }
    // Real exports unit-suffix their headers: "Max depth (m)" normalises to
    // "maxdepthm". Accept a known column name as a prefix of the header.
    for (final n in names) {
      if (n.length < 3) continue;
      for (final entry in col.entries) {
        if (entry.key.startsWith(n)) return entry.value;
      }
    }
    return null;
  }

  final dateIdx = find([
    'date', 'divedate', 'datetime', 'startdatetime', 'starttime', 'date/time',
  ]);
  final depthIdx = find([
    'maxdepth', 'maximumdepth', 'maxdepthm', 'depth', 'depthm', 'maxdepthmeters',
  ]);
  if (dateIdx == null || depthIdx == null) {
    throw const ImportParseException(
      'Could not find date and depth columns. Expected headers like '
      '"Date" and "Max depth".',
    );
  }
  final durationIdx = find([
    'duration', 'divetime', 'durationmin', 'durationminutes', 'bottomtime',
  ]);
  final avgIdx = find(['avgdepth', 'averagedepth', 'meandepth', 'avgdepthm']);
  final tempIdx = find([
    'temperature', 'temp', 'watertemp', 'watertemperature', 'bottomtemp',
    'minimumtemperature', 'tempmin',
  ]);
  final siteIdx = find(['site', 'divesite', 'location', 'place', 'sitename']);
  final buddyIdx = find(['buddy', 'buddy1', 'divebuddy', 'partner', 'buddy.name']);
  final notesIdx = find(['notes', 'note', 'comment', 'comments']);

  String? cell(List<String> row, int? idx) {
    if (idx == null || idx >= row.length) return null;
    final v = row[idx].trim();
    return v.isEmpty ? null : v;
  }

  final dives = <ParsedDive>[];
  for (final line in lines.skip(1)) {
    if (dives.length >= _maxDives) break;
    final row = _splitRow(line, delimiter);
    final date = parseFlexibleDate(cell(row, dateIdx));
    if (date == null) continue;
    final depth = _numeric(cell(row, depthIdx));
    if (depth == null) continue;
    final duration = _parseDuration(cell(row, durationIdx));
    final temp = _numeric(cell(row, tempIdx));

    dives.add(
      ParsedDive(
        diveDate: date,
        maxDepthM: depth < 0 ? 0 : depth,
        durationMin: duration,
        siteName: cell(row, siteIdx),
        avgDepthM: _numeric(cell(row, avgIdx)),
        waterTempBottomC: temp,
        buddyName: cell(row, buddyIdx),
        notes: cell(row, notesIdx),
      ),
    );
  }
  if (dives.isEmpty) {
    throw const ImportParseException(
      'No rows had a usable date and depth.',
    );
  }
  return dives;
}

String _norm(String header) =>
    header.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');

/// Picks the column delimiter from a row, counting only delimiters outside
/// quoted fields. Tab, semicolon, comma, in that order on a tie.
String _detectDelimiter(String line) {
  const candidates = ['\t', ';', ','];
  final counts = <String, int>{for (final c in candidates) c: 0};
  var inQuotes = false;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (ch == '"') {
      if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
        i++;
      } else {
        inQuotes = !inQuotes;
      }
    } else if (!inQuotes) {
      counts[ch] = (counts[ch] ?? 0) + 1;
    }
  }
  var best = ',';
  for (final c in candidates) {
    if ((counts[c] ?? 0) > (counts[best] ?? 0)) best = c;
  }
  return best;
}

/// Splits one CSV/TSV row, honouring double-quoted fields. [delimiter] comes
/// from the header row so a quoted field can never change the column count.
List<String> _splitRow(String line, [String? delimiter]) {
  final delim = delimiter ?? _detectDelimiter(line);
  final fields = <String>[];
  final buf = StringBuffer();
  var inQuotes = false;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (ch == '"') {
      if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
        buf.write('"');
        i++;
      } else {
        inQuotes = !inQuotes;
      }
    } else if (ch == delim && !inQuotes) {
      fields.add(buf.toString());
      buf.clear();
    } else {
      buf.write(ch);
    }
  }
  fields.add(buf.toString());
  return fields.map((f) => f.trim()).toList();
}

/// Minutes from a duration cell. "45:23" and "1:02:33" are clock values;
/// a bare number is read as minutes.
/// shortcut: bare-number unit is assumed minutes, not seconds — revisit if a
/// tester exports raw seconds.
int _parseDuration(String? cell) {
  if (cell == null) return 1;
  final cleaned = cell.replaceAll(RegExp(r'[^0-9:.]'), '').trim();
  if (cleaned.isEmpty) return 1;
  if (cleaned.contains(':')) {
    final parts = cleaned.split(':').map((p) => int.tryParse(p) ?? 0).toList();
    var minutes = 0;
    if (parts.length == 3) {
      minutes = parts[0] * 60 + parts[1] + (parts[2] >= 30 ? 1 : 0);
    } else if (parts.length == 2) {
      minutes = parts[0] + (parts[1] >= 30 ? 1 : 0);
    }
    return minutes < 1 ? 1 : minutes;
  }
  final n = int.tryParse(cleaned.split('.').first);
  final m = n ?? 1;
  return m < 1 ? 1 : m;
}

// ---------------------------------------------------------------------------
// Dates
// ---------------------------------------------------------------------------

/// Reads the date part out of the formats dive exports actually use:
/// `2026-10-05`, `2026-10-05T08:30:00`, `05/10/2026`, `05.10.2026`.
/// shortcut: a bare `05/10/2026` is read day-first (European exports); only a
/// value with a component over 12 flips it to month-first.
DateTime? parseFlexibleDate(String? raw) {
  if (raw == null) return null;
  final text = raw.trim();
  if (text.isEmpty) return null;

  final iso = RegExp(r'^(\d{4})[./-](\d{1,2})[./-](\d{1,2})').firstMatch(text);
  if (iso != null) {
    return _date(
      int.parse(iso.group(1)!),
      int.parse(iso.group(2)!),
      int.parse(iso.group(3)!),
    );
  }

  final dmy =
      RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{4})').firstMatch(text);
  if (dmy != null) {
    final a = int.parse(dmy.group(1)!);
    final b = int.parse(dmy.group(2)!);
    final year = int.parse(dmy.group(3)!);
    // Prefer day-first unless only the second number can be the day.
    if (a > 12 && b <= 12) return _date(year, b, a);
    return _date(year, b, a) ?? _date(year, a, b);
  }
  return null;
}

DateTime? _date(int year, int month, int day) {
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final d = DateTime(year, month, day);
  if (d.year != year || d.month != month || d.day != day) return null;
  return d;
}

/// Stable identity of an imported dive: its date, duration and bottom depth.
/// Re-importing the same file must update nothing and add nothing, and two
/// real dives almost never share all three.
String importFingerprint(ParsedDive dive) {
  final date =
      '${dive.diveDate.year.toString().padLeft(4, '0')}-'
      '${dive.diveDate.month.toString().padLeft(2, '0')}-'
      '${dive.diveDate.day.toString().padLeft(2, '0')}';
  return '$date|${dive.durationMin}|${dive.maxDepthM.toStringAsFixed(1)}';
}
