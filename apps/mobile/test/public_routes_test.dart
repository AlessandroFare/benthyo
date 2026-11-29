import 'package:benthyo/core/router/app_router.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('guest routes', () {
    test('chart, site, species and sightings reads are public', () {
      expect(isPublicRoute('/map'), isTrue);
      expect(isPublicRoute('/dive-sites/abc'), isTrue);
      expect(isPublicRoute('/species'), isTrue);
      expect(isPublicRoute('/species/123'), isTrue);
      expect(isPublicRoute('/sightings'), isTrue);
      expect(isPublicRoute('/u/diver'), isTrue);
      expect(isPublicRoute('/album/abc'), isTrue);
    });

    test('writes and personal screens stay behind sign-in', () {
      expect(isPublicRoute('/species/identify'), isFalse);
      expect(isPublicRoute('/species/quiz'), isFalse);
      expect(isPublicRoute('/dive-logs'), isFalse);
      expect(isPublicRoute('/dive-logs/quick'), isFalse);
      expect(isPublicRoute('/sightings/add'), isFalse);
      expect(isPublicRoute('/profile'), isFalse);
      expect(isPublicRoute('/challenges'), isFalse);
    });
  });
}
