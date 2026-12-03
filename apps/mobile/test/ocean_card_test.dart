import 'package:benthyo/core/widgets/ocean_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A card is a button on web and desktop too: Tab reaches it, Enter runs it,
/// and the focus ring is drawn over the edge so nothing shifts.
void main() {
  testWidgets('a card can be reached and activated with the keyboard',
      (tester) async {
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: OceanCard(
              onTap: () => taps++,
              child: const Text('Advanced / AOW'),
            ),
          ),
        ),
      ),
    );

    expect(taps, 0);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(taps, 1);
  });

  testWidgets('a card with no action stays out of the focus order',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: OceanCard(child: Text('A day, not a button'))),
        ),
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    expect(
      FocusManager.instance.primaryFocus?.context?.widget,
      isNot(isA<FocusableActionDetector>()),
    );
  });
}