import 'package:benthyo/core/models/enums.dart';
import 'package:benthyo/core/widgets/ui_kit.dart';
import 'package:benthyo/features/dive_sites/dive_sites_providers.dart';
import 'package:benthyo/features/onboarding/onboarding_providers.dart';
import 'package:benthyo/features/onboarding/onboarding_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// The onboarding has one rule: every question changes something. These tests
/// hold it to that — the level sets the chart's difficulty, and the intent
/// picks the first win's words — without touching the network.
void main() {
  group('the level answer', () {
    test('opens the chart on the depth the diver can actually reach', () {
      expect(
        DiverLevel.justStarting.chartFilters.difficulty,
        SiteDifficulty.beginner,
      );
      expect(DiverLevel.openWater.chartFilters.maxDepth, 18);
      expect(DiverLevel.advanced.chartFilters.maxDepth, 30);
      // A technical diver is the one answer that filters nothing out.
      expect(DiverLevel.technical.chartFilters.isEmpty, isTrue);
    });

    test('every level has its own label and consequence', () {
      final labels = DiverLevel.values.map((l) => l.label).toSet();
      final blurbs = DiverLevel.values.map((l) => l.blurb).toSet();
      expect(labels, hasLength(DiverLevel.values.length));
      expect(blurbs, hasLength(DiverLevel.values.length));
    });
  });

  testWidgets('the level is applied to the chart and the intent to the result',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: OnboardingScreen()),
      ),
    );

    // The promise repeats the landing page's headline.
    expect(
      find.text('Find the dive site, book the boat, keep the logbook.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Start'));
    // Nudi breathes forever, so settle on a fixed clock instead: one frame to
    // start the page animation, then past its 400 ms.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('How far can you go?'), findsOneWidget);
    await tester.tap(find.text('Advanced / AOW'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(
      container.read(diveSiteFiltersProvider).maxDepth,
      30,
    );

    expect(find.text('What do you want first?'), findsOneWidget);
    await tester.tap(find.text('Log a dive'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // The result repeats both answers and changes the first win.
    expect(find.text('Log your first dive.'), findsOneWidget);
    expect(find.text('Advanced / AOW  ·  Log a dive'), findsOneWidget);
    expect(find.widgetWithText(AppCta, 'Log a dive'), findsOneWidget);
  });
}