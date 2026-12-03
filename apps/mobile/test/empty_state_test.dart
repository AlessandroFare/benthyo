import 'package:benthyo/core/mascot/benthyo_mascot.dart';
import 'package:benthyo/core/settings/units.dart';
import 'package:benthyo/core/widgets/empty_state.dart';
import 'package:benthyo/core/widgets/sounding.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Nudi now speaks on the quiet screens, plus the one loud one. These check he
/// fits: no overflow on a small phone, and the saved depth is still said.
void main() {
  Widget phone(Widget child) => MediaQuery(
        // 320×568: the smallest screen the app still supports.
        data: const MediaQueryData(size: Size(320, 568)),
        child: MaterialApp(home: Scaffold(body: child)),
      );

  testWidgets('the dive-saved sounding fits a small phone with Nudi on it',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(phone(const SizedBox()));
    final context = tester.element(find.byType(SizedBox));
    // Not awaited: the sounding closes itself when the count-up ends.
    showSounding(context, depthM: 27, units: const Units(UnitSystem.metric));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.byType(BenthyoMascot), findsOneWidget);
    expect(find.text('Dive logged.'), findsOneWidget);
  });

  testWidgets('an empty state with Nudi fits and keeps its action',
      (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    var tapped = false;
    await tester.pumpWidget(
      phone(
        EmptyState(
          mascot: MascotMood.idle,
          title: 'No saved sites',
          subtitle: 'Open a dive site and tap the bookmark',
          actionLabel: 'Explore the map',
          onAction: () => tapped = true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isNull);
    expect(find.byType(BenthyoMascot), findsOneWidget);
    await tester.tap(find.text('Explore the map'));
    expect(tapped, isTrue);
  });
}