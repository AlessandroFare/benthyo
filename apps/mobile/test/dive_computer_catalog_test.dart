import 'package:flutter_test/flutter_test.dart';
import 'package:benthyo/features/dive_logs/ble/dive_computer_catalog.dart';

void main() {
  group('dive computer catalogue', () {
    test('covers more than a hundred models', () {
      expect(supportedDiveComputerCount, greaterThanOrEqualTo(100));
    });

    test('no model is listed twice in a group', () {
      for (final group in diveComputerGroups) {
        final seen = <String>{};
        for (final model in group.models) {
          expect(
            seen.add(model.toLowerCase()),
            isTrue,
            reason: '${group.brand} lists "$model" twice',
          );
        }
      }
    });

    test('recognises a Shearwater Perdix as an in-app sync', () {
      final match = matchDiveComputer('Perdix 2');
      expect(match?.brand, 'Shearwater');
      expect(match?.model, 'Perdix 2');
      expect(match?.path, ComputerPath.inApp);
    });

    test('a Suunto D5 syncs in app, a Suunto Zoop needs a file', () {
      expect(matchDiveComputer('Suunto D5')?.path, ComputerPath.inApp);
      expect(matchDiveComputer('Suunto Zoop')?.path, ComputerPath.uddf);
    });

    test('recognises a Garmin Descent from the advertising name', () {
      final match = matchDiveComputer('Garmin Descent Mk2i');
      expect(match?.brand, 'Garmin');
      expect(match?.path, ComputerPath.inApp);
    });

    test('a Mares Genius routes to a UDDF export', () {
      final match = matchDiveComputer('Mares Genius');
      expect(match?.brand, 'Mares');
      expect(match?.path, ComputerPath.uddf);
      expect(match?.label, 'Mares Genius');
    });

    test('the longest model wins over a shorter one', () {
      // "Descent Mk2i" must not fall back to the bare "Mk2" reading.
      final match = matchDiveComputer('Descent Mk2i');
      expect(match?.model, 'Descent Mk2i');
    });

    test('an unrelated device is not recognised', () {
      expect(matchDiveComputer('JBL Flip 6'), isNull);
      expect(matchDiveComputer(''), isNull);
    });

    test('a bare brand name is recognised without a model', () {
      final match = matchDiveComputer('Oceanic');
      expect(match?.brand, 'Oceanic');
      expect(match?.model, isNull);
      expect(match?.path, ComputerPath.uddf);
    });
  });
}