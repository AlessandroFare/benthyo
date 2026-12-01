import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:benthyo/core/offline/postgrest_failure.dart';

PostgrestException _err(String? code) =>
    PostgrestException(message: 'boom', code: code);

void main() {
  group('isTransientPostgrestFailure', () {
    test('a SQLSTATE refusal is permanent, so it is not queued', () {
      expect(isTransientPostgrestFailure(_err('42501')), isFalse); // RLS
      expect(isTransientPostgrestFailure(_err('23505')), isFalse); // unique
    });

    test('a 5xx host failure is transient, so it is queued', () {
      expect(isTransientPostgrestFailure(_err('500')), isTrue);
      expect(isTransientPostgrestFailure(_err('503')), isTrue);
    });

    test('a 4xx HTTP status is permanent', () {
      expect(isTransientPostgrestFailure(_err('404')), isFalse);
    });

    test('a missing code is permanent', () {
      expect(isTransientPostgrestFailure(_err(null)), isFalse);
    });
  });
}
