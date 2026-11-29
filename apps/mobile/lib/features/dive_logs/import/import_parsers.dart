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
  // A Windows export often starts with a UTF-8 BOM; without this the file is
  // taken for CSV and never parsed.
  final head = content.replaceFirst(RegExp(r'^\uFEFF'), '').trimLeft();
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

  // A UDCF dive declares no bottom depth, only its samples (and often no
  // duration): the deepest sample is the max depth, the last one the dive time.
  var deepestSample = 0.0;
  for (final sample in samples) {
    final depth = (sample['depth_m'] as num).toDouble();
    if (depth > deepestSample) deepestSample = depth;
  }
  final maxDepthM = _numeric(_textBetween(block, 'greatestdepth')) ??
      _numeric(_textBetween(block, 'maxdepth')) ??
      (samples.isEmpty
          ? _numeric(_textBetween(block, 'depth'))
          : deepestSample) ??
      0;
  final declaredSec = _numeric(_textBetween(block, 'duration')) ??
      _numeric(_textBetween(block, 'diveduration'));
  final durationSec = declaredSec ??
      (samples.isEmpty ? 0.0 : (samples.last['t_sec'] as num).toDouble());
  final avgDepthM = _numeric(_textBetween(block, 'averagedepth')) ??
      _numeric(_textBetween(block, 'meandepth'));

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

  // The column and the header that matched it: the header carries the unit
  // ("Max depth (ft)"), which the value has to be converted from.
  ({int index, String header})? find(List<String> names) {
    for (final n in names) {
      final idx = col[n];
      if (idx != null) return (index: idx, header: n);
    }
    // Real exports unit-suffix their headers: "Max depth (m)" normalises to
    // "maxdepthm". Accept a known column name as a prefix of the header.
    for (final n in names) {
      if (n.length < 3) continue;
      for (final entry in col.entries) {
        if (entry.key.startsWith(n)) {
          return (index: entry.value, header: entry.key);
        }
      }
    }
    return null;
  }

  final dateCol = find([
    'date', 'divedate', 'datetime', 'startdatetime', 'starttime', 'start',
    'entrytime', 'entrydate', 'divedatetime', 'datetimeofdive',
  ]);
  final depthCol = find([
    'maxdepth', 'maximumdepth', 'depth', 'deepest', 'deepestdepth',
    'maxdepthmetres', 'maxdepthmeters',
  ]);
  if (dateCol == null || depthCol == null) {
    throw const ImportParseException(
      'Could not find date and depth columns. Expected headers like '
      '"Date" and "Max depth".',
    );
  }
  final durationCol = find([
    'duration', 'divetime', 'bottomtime', 'runtime', 'totalduration',
    'diveduration', 'durationminutes', 'durationmins', 'durationmin',
  ]);
  final avgCol = find(['avgdepth', 'averagedepth', 'meandepth']);
  final tempCol = find([
    'temperature', 'temp', 'watertemp', 'watertemperature', 'bottomtemp',
    'bottomtemperature', 'minimumtemperature', 'tempmin', 'mintemp',
  ]);
  final siteCol = find([
    'site', 'divesite', 'location', 'place', 'spot', 'sitename',
  ]);
  final buddyCol = find([
    'buddy', 'buddy1', 'divebuddy', 'partner', 'buddyname',
  ]);
  final notesCol = find(['notes', 'note', 'comment', 'comments', 'description']);

  // Units come from the header, not the value: a US export writes feet and
  // Fahrenheit, and a bare number under a seconds column is seconds.
  final depthFeet = _headerIsFeet(depthCol.header);
  final avgFeet = avgCol != null && _headerIsFeet(avgCol.header);
  final tempFahrenheit = tempCol != null && _headerIsFahrenheit(tempCol.header);
  final durationSeconds =
      durationCol != null && _headerIsSeconds(durationCol.header);

  String? cell(List<String> row, ({int index, String header})? column) {
    if (column == null || column.index >= row.length) return null;
    final v = row[column.index].trim();
    return v.isEmpty ? null : v;
  }

  final dives = <ParsedDive>[];
  for (final line in lines.skip(1)) {
    if (dives.length >= _maxDives) break;
    final row = _splitRow(line, delimiter);
    final date = parseFlexibleDate(cell(row, dateCol));
    if (date == null) continue;
    final depthRaw = _numeric(cell(row, depthCol));
    if (depthRaw == null) continue;
    final depthM = depthFeet ? depthRaw * 0.3048 : depthRaw;
    final avgRaw = _numeric(cell(row, avgCol));
    final tempRaw = _numeric(cell(row, tempCol));

    dives.add(
      ParsedDive(
        diveDate: date,
        maxDepthM: depthM < 0 ? 0 : depthM,
        durationMin: _durationMinutes(
          cell(row, durationCol),
          seconds: durationSeconds,
        ),
        siteName: cell(row, siteCol),
        avgDepthM:
            avgRaw == null ? null : (avgFeet ? avgRaw * 0.3048 : avgRaw),
        waterTempBottomC: tempRaw == null
            ? null
            : (tempFahrenheit ? (tempRaw - 32) * 5 / 9 : tempRaw),
        buddyName: cell(row, buddyCol),
        notes: cell(row, notesCol),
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

/// Minutes from a duration cell. "45:23" and "1:02:33" are clock values; a
/// bare number is read in the column's unit (minutes unless the header says
/// seconds).
/// shortcut: a clock value under a seconds column is still read as a clock;
/// revisit if a tester exports raw seconds as "mm:ss".
int _durationMinutes(String? cell, {bool seconds = false}) {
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
  final n = int.tryParse(cleaned.split('.').first) ?? 1;
  final minutes = seconds ? (n / 60).round() : n;
  return minutes < 1 ? 1 : minutes;
}

/// A depth header in feet ("Max depth (ft)", "Maximum depth in feet").
bool _headerIsFeet(String header) =>
    header.endsWith('ft') || header.contains('feet') || header.endsWith('foot');

/// A duration header in seconds ("Duration (s)", "Dive time (sec)").
bool _headerIsSeconds(String header) =>
    header.contains('second') ||
    header.endsWith('secs') ||
    header.endsWith('sec');

/// A temperature header in Fahrenheit ("Water temp (°F)").
bool _headerIsFahrenheit(String header) =>
    header.endsWith('f') && !header.endsWith('ft');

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
