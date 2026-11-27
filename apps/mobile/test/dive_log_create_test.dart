import 'package:flutter_test/flutter_test.dart';

import 'package:benthyo/core/models/enums.dart';
import 'package:benthyo/core/models/training.dart';
import 'package:benthyo/features/dive_logs/dive_logs_providers.dart';

void main() {
  group('validateDiveLogInput', () {
    test('accepts valid dive log input', () {
      final result = validateDiveLogInput(
        diveDate: DateTime(2024, 6, 1),
        maxDepthM: 28.5,
        durationMin: 45,
        avgDepthM: 18.0,
        rating: 4,
        tankStartBar: 200,
        tankEndBar: 50,
      );

      expect(result.isValid, isTrue);
      expect(result.errors, isEmpty);
    });

    test('rejects future dive date', () {
      final future = DateTime.now().add(const Duration(days: 1));
      final result = validateDiveLogInput(
        diveDate: future,
        maxDepthM: 20,
        durationMin: 40,
      );

      expect(result.isValid, isFalse);
      expect(result.errors['dive_date'], isNotNull);
    });

    test('rejects avg depth greater than max depth', () {
      final result = validateDiveLogInput(
        diveDate: DateTime(2024, 1, 1),
        maxDepthM: 20,
        durationMin: 40,
        avgDepthM: 25,
      );

      expect(result.isValid, isFalse);
      expect(result.errors['avg_depth_m'], isNotNull);
    });

    test('rejects invalid tank pressures', () {
      final result = validateDiveLogInput(
        diveDate: DateTime(2024, 1, 1),
        maxDepthM: 20,
        durationMin: 40,
        tankStartBar: 100,
        tankEndBar: 150,
      );

      expect(result.isValid, isFalse);
      expect(result.errors['tank_end_bar'], isNotNull);
    });
  });

  group('DiveLogCreateInput', () {
    test('serializes payload matching DB column names', () {
      final input = DiveLogCreateInput(
        diveDate: DateTime(2024, 3, 15),
        maxDepthM: 32,
        durationMin: 50,
        gasMix: GasMix.nitrox32,
        buddyName: 'Alex',
        rating: 5,
      );

      final payload = input.toPayload('user-123', 'log-456');

      expect(payload['user_id'], 'user-123');
      expect(payload['id'], 'log-456');
      expect(payload['dive_date'], '2024-03-15');
      expect(payload['max_depth_m'], 32);
      expect(payload['duration_min'], 50);
      expect(payload['gas_mix'], 'nitrox32');
      expect(payload['buddy_name'], 'Alex');
      expect(payload['rating'], 5);
      expect(payload['synced_at'], isNotNull);
    });

    test('queued payloads stay pending until the server confirms', () {
      final input = DiveLogCreateInput(
        diveDate: DateTime(2024, 3, 15),
        maxDepthM: 32,
        durationMin: 50,
      );

      final payload = input.toPayload('user-123', 'log-456', synced: false);

      expect(payload.containsKey('synced_at'), isFalse);
    });

    test('serializes entry and exit times', () {
      final input = DiveLogCreateInput(
        diveDate: DateTime(2024, 3, 15),
        maxDepthM: 18,
        durationMin: 45,
        entryTime: DateTime(2024, 3, 15, 9, 30),
        exitTime: DateTime(2024, 3, 15, 10, 15),
      );

      final payload = input.toPayload('user-123', 'log-456');

      expect(payload['entry_time'], '2024-03-15T09:30:00.000');
      expect(payload['exit_time'], '2024-03-15T10:15:00.000');
    });
  });

  group('Dive type', () {
    test('queued payloads carry the type and default to scuba', () {
      final snorkel = DiveLogCreateInput(
        diveDate: DateTime(2024, 3, 15),
        maxDepthM: 5,
        durationMin: 30,
        diveType: DiveType.snorkel,
      );
      expect(snorkel.toPayload('user-123', 'log-456')['dive_type'], 'snorkel');

      final legacy = DiveLogCreateInput(
        diveDate: DateTime(2024, 3, 15),
        maxDepthM: 20,
        durationMin: 45,
      );
      expect(legacy.toPayload('user-123', 'log-789')['dive_type'], 'scuba');
    });

    test('old rows and old cached payloads read as scuba', () {
      expect(DiveTypeX.fromDb(null), DiveType.scuba);
      expect(DiveTypeX.fromDb('freedive'), DiveType.freedive);
      expect(DiveTypeX.fromDb('submarine'), DiveType.scuba);
    });
  });

  group('calculateSacLpm', () {
    test('returns surface consumption for a known dive', () {
      final sac = calculateSacLpm(
        durationMin: 40,
        tankStartBar: 200,
        tankEndBar: 50,
        tankSizeL: 12,
        avgDepthM: 20,
      );

      // 150 bar × 12 L / 40 min / 3 bar ambient.
      expect(sac, closeTo(15, 0.001));
    });

    test('returns null without gas use', () {
      expect(
        calculateSacLpm(
          durationMin: 40,
          tankStartBar: 100,
          tankEndBar: 100,
          tankSizeL: 12,
          avgDepthM: 20,
        ),
        isNull,
      );
    });
  });

  group('Training dive', () {
    test('a training log carries its kind and course in the payload', () {
      final input = DiveLogCreateInput(
        diveDate: DateTime(2024, 6, 2),
        maxDepthM: 12,
        durationMin: 40,
        logKind: LogKind.training,
        trainingCourseId: 'course-1',
      );

      final payload = input.toPayload('user-123', 'log-456');

      expect(payload['log_kind'], 'training');
      expect(payload['training_course_id'], 'course-1');
    });

    test('a recreational log defaults its kind and has no course', () {
      final input = DiveLogCreateInput(
        diveDate: DateTime(2024, 6, 2),
        maxDepthM: 20,
        durationMin: 45,
      );

      final payload = input.toPayload('user-123', 'log-789');

      expect(payload['log_kind'], 'recreational');
      expect(payload['training_course_id'], isNull);
    });

    test('old rows without a log_kind read as recreational', () {
      expect(LogKindX.fromDb(null), LogKind.recreational);
      expect(LogKindX.fromDb('training'), LogKind.training);
      expect(LogKindX.fromDb('nonsense'), LogKind.recreational);
    });

    test('verification tokens parse with their skills', () {
      final preview = VerificationPreview.fromJson({
        'status': 'pending',
        'dive_log_id': 'log-1',
        'dive_number': 42,
        'course_name': 'Open Water Diver',
        'diver_name': 'Maya',
        'skills': [
          {'name': 'Mask clearing', 'completed': true},
          {'name': 'Safety stop', 'completed': false},
        ],
      });

      expect(preview.status, VerificationStatus.pending);
      expect(preview.diverName, 'Maya');
      expect(preview.skills, hasLength(2));
      expect(preview.skills.first.completed, isTrue);
      expect(preview.skills.last.name, 'Safety stop');
    });
  });
}
