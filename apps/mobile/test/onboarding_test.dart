import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:benthyo/features/onboarding/onboarding_providers.dart';

/// The onboarding screen itself — promise, level, intent, result, and what each
/// answer changes — is covered in `onboarding_flow_test.dart`. This file holds
/// the stored "seen it" flag the router reads on every start.
void main() {
  group('OnboardingProviders', () {
    test('onboarding defaults to not completed', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(() => container.dispose());

      // Read the notifier to trigger initialization; the value is checked below.
      container.read(onboardingNotifierProvider.notifier);
      expect(container.read(onboardingNotifierProvider), isFalse);
    });

    test('complete() marks onboarding as done', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(() => container.dispose());

      final notifier = container.read(onboardingNotifierProvider.notifier);
      await notifier.complete();
      expect(container.read(onboardingNotifierProvider), isTrue);
    });

    test('reset() allows re-triggering onboarding', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(() => container.dispose());

      await container.read(onboardingNotifierProvider.notifier).complete();
      expect(container.read(onboardingNotifierProvider), isTrue);
      await container.read(onboardingNotifierProvider.notifier).reset();
      expect(container.read(onboardingNotifierProvider), isFalse);
    });
  });
}