import 'package:flutter_test/flutter_test.dart';
import 'package:benthyo/core/models/dive_log.dart';
import 'package:benthyo/core/models/enums.dart';
import 'package:benthyo/features/dive_logs/export/dive_csv.dart';
import 'package:benthyo/features/dive_logs/import/import_parsers.dart';

void main() {
  group('UDDF', () {
    test('reads dives with depth, temperature and profile samples', () {
      const xml = '''
<?xml version="1.0" encoding="UTF-8"?>
<uddf xmlns="http://www.streit.cc/uddf/3.2/" version="3.2.0">
  <generator><name>Subsurface</name><version>6.0</version></generator>
  <profiledata>
    <repetitiongroup id="rg1">
      <dive id="dive1">
        <informationbeforedive><divenumber>12</divenumber>
          <datetime>2026-10-05T08:30:00</datetime>
        </informationbeforedive>
        <samples>
          <sample><divetime>0</divetime><depth>0.5</depth><temperature>24.1</temperature></sample>
          <sample><divetime>60</divetime><depth>12.4</depth><temperature>22.8</temperature></sample>
          <sample><divetime>120</divetime><depth>28.0</depth><temperature>18.3</temperature></sample>
        </samples>
        <informationafterdive>
          <greatestdepth>28.0</greatestdepth>
          <diveduration>2820</diveduration>
          <averagedepth>17.2</averagedepth>
        </informationafterdive>
      </dive>
    </repetitiongroup>
  </profiledata>
</uddf>
''';
      final dives = parseUddf(xml);
      expect(dives, hasLength(1));
      final dive = dives.single;
      expect(dive.diveDate, DateTime(2026, 10, 5));
      expect(dive.maxDepthM, 28.0);
      expect(dive.durationMin, 47);
      expect(dive.avgDepthM, 17.2);
      expect(dive.waterTempBottomC, 18.3);
      expect(dive.profileSamples, hasLength(3));
      expect(dive.profileSamples[1]['t_sec'], 60);
      expect(dive.profileSamples[1]['depth_m'], 12.4);
      expect(dive.profileSamples[1]['temp_c'], 22.8);
    });

    test('reads the UDDF waypoint form', () {
      const xml = '<uddf><profiledata><dive><informationbeforedive>'
          '<datetime>2026-10-05</datetime></informationbeforedive>'
          '<samples>'
          '<waypoint><divetime>0</divetime><depth>0</depth></waypoint>'
          '<waypoint><divetime>60</divetime><depth>20</depth></waypoint>'
          '</samples>'
          '<informationafterdive><greatestdepth>20</greatestdepth>'
          '<diveduration>600</diveduration></informationafterdive>'
          '</dive></profiledata></uddf>';
      final dive = parseUddf(xml).single;
      expect(dive.profileSamples, hasLength(2));
      expect(dive.durationMin, 10);
    });

    test('a UDCF dive with only samples takes depth and time from them', () {
      const xml = '<udcf><dive><informationbeforedive>'
          '<datetime>2026-10-05</datetime></informationbeforedive>'
          '<samples>'
          '<sample><divetime>0</divetime><depth>0</depth></sample>'
          '<sample><divetime>600</divetime><depth>22.5</depth></sample>'
          '<sample><divetime>1800</divetime><depth>18</depth></sample>'
          '</samples></dive></udcf>';
      final dive = parseUddf(xml).single;
      expect(dive.maxDepthM, 22.5);
      expect(dive.durationMin, 30);
    });

    test('throws when the file has no dives', () {
      expect(
        () => parseUddf('<uddf><generator><name>x</name></generator></uddf>'),
        throwsA(isA<ImportParseException>()),
      );
    });
  });

  group('CSV', () {
    test('reads a comma CSV with a header row', () {
      const csv = 'Date,Max depth,Duration,Temperature,Site,Buddy\n'
          '2026-10-05,28.0,47,18.3,Secca della Colobara,Elena Costa\n'
          '2026-10-06,12.4,38,21.0,Pomonte Wreck,\n';
      final dives = parseCsv(csv);
      expect(dives, hasLength(2));
      expect(dives.first.diveDate, DateTime(2026, 10, 5));
      expect(dives.first.maxDepthM, 28.0);
      expect(dives.first.durationMin, 47);
      expect(dives.first.waterTempBottomC, 18.3);
      expect(dives.first.siteName, 'Secca della Colobara');
      expect(dives.first.buddyName, 'Elena Costa');
      expect(dives.last.maxDepthM, 12.4);
    });

    test('reads a semicolon CSV with comma decimals and clock duration', () {
      const csv = 'Date;Max depth;Duration;Temp\n'
          '05/10/2026;28,0;47:00;18,3\n';
      final dives = parseCsv(csv);
      expect(dives.single.diveDate, DateTime(2026, 10, 5));
      expect(dives.single.maxDepthM, 28.0);
      expect(dives.single.durationMin, 47);
    });

    test('reads a tab separated CSV', () {
      const csv = 'Date\tDepth\tDuration\n2026/10/05\t28\t47\n';
      final dives = parseCsv(csv);
      expect(dives.single.diveDate, DateTime(2026, 10, 5));
      expect(dives.single.maxDepthM, 28);
    });

    test('reads a US export: feet, Fahrenheit, seconds', () {
      const csv =
          'Date,Max depth (ft),Avg depth (ft),Duration (sec),Water temp (\u00b0F)\n'
          '2026-10-05,92,56,2820,64.4\n';
      final dive = parseCsv(csv).single;
      expect(dive.maxDepthM, closeTo(28.04, 0.1));
      expect(dive.avgDepthM, closeTo(17.07, 0.1));
      expect(dive.durationMin, 47);
      expect(dive.waterTempBottomC, closeTo(18.0, 0.1));
    });

    test('skips a units row written under the header', () {
      const csv = 'Date,Max depth,Duration\n(-),(m),(min)\n2026-10-05,28,47\n';
      final dive = parseCsv(csv).single;
      expect(dive.maxDepthM, 28);
      expect(dive.durationMin, 47);
    });

    test('reads a Suunto-style header with periods', () {
      const csv = 'Start time,Dive time,Max. depth,Water temp.\n'
          '2026-10-05 08:30,47:00,28.0,18.3\n';
      final dive = parseCsv(csv).single;
      expect(dive.maxDepthM, 28.0);
      expect(dive.durationMin, 47);
      expect(dive.waterTempBottomC, 18.3);
    });

    test('throws when date or depth columns are missing', () {
      expect(
        () => parseCsv('Foo,Bar\n1,2\n'),
        throwsA(isA<ImportParseException>()),
      );
    });

    test('reads unit-suffixed headers', () {
      const csv = 'Date,Max depth (m),Avg depth (m),Duration (min),Temperature (\u00b0C)\n'
          '2026-10-05,28.0,17.2,47,18.3\n';
      final dive = parseCsv(csv).single;
      expect(dive.maxDepthM, 28.0);
      expect(dive.avgDepthM, 17.2);
      expect(dive.durationMin, 47);
      expect(dive.waterTempBottomC, 18.3);
    });

    test('a quoted semicolon does not change the delimiter', () {
      const csv = 'Date,Max depth,Notes\n'
          '2026-10-05,28.0,"drift; hold the line"\n';
      final dive = parseCsv(csv).single;
      expect(dive.maxDepthM, 28.0);
      expect(dive.notes, 'drift; hold the line');
    });
  });

  group('CSV export', () {
    DiveLog log() => DiveLog(
          id: 'abc12345-0000-0000-0000-000000000000',
          userId: 'u1',
          diveSiteId: 's1',
          diveDate: DateTime(2026, 10, 5),
          diveNumber: 7,
          maxDepthM: 28.0,
          avgDepthM: 17.2,
          durationMin: 47,
          waterTempBottomC: 18.3,
          tankStartBar: 200,
          tankEndBar: 50,
          gasMix: GasMix.air,
          buddyName: 'Elena Costa',
          notes: 'Saw a barracuda, then; a wreck',
          createdAt: DateTime(2026, 10, 5),
          updatedAt: DateTime(2026, 10, 5),
        );

    test('a Benthyo export imports back into Benthyo', () {
      final csv = buildDiveLogCsv(
        [log()],
        siteNames: {'s1': 'Secca della Colobara'},
      );
      final dive = parseCsv(csv).single;
      expect(dive.diveDate, DateTime(2026, 10, 5));
      expect(dive.maxDepthM, 28.0);
      expect(dive.avgDepthM, 17.2);
      expect(dive.durationMin, 47);
      expect(dive.waterTempBottomC, 18.3);
      expect(dive.siteName, 'Secca della Colobara');
      expect(dive.buddyName, 'Elena Costa');
      expect(dive.notes, 'Saw a barracuda, then; a wreck');
    });

    test('row count matches the logs', () {
      final csv = buildDiveLogCsv([log(), log()]);
      final rows = csv.trim().split('\n');
      expect(rows, hasLength(3)); // header + two dives
      expect(rows.first, diveCsvColumns.join(','));
    });
  });

  group('dates', () {
    test('day-first for a bare European date', () {
      expect(parseFlexibleDate('05/10/2026'), DateTime(2026, 10, 5));
    });

    test('flips to month-first only when the day cannot be first', () {
      expect(parseFlexibleDate('10/13/2026'), DateTime(2026, 10, 13));
    });

    test('rejects nonsense', () {
      expect(parseFlexibleDate('tomorrow'), isNull);
      expect(parseFlexibleDate(null), isNull);
    });
  });
}
