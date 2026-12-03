import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:benthyo/core/settings/units.dart';
import 'package:benthyo/core/theme/app_theme.dart';
import 'package:benthyo/core/widgets/sounding.dart';

Widget _host({
  bool reduceMotion = false,
  int depthM = 24,
  Units units = const Units(UnitSystem.metric),
}) {
  return MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: child!,
    ),
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => showSounding(
              context,
              depthM: depthM,
              units: units,
            ),
            child: const Text('save'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('sounding drops the plumb, counts depth and closes itself',
      (tester) async {
    await tester.pumpWidget(_host());
    await tester.tap(find.text('save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('BENTHYO · SOUNDING'), findsOneWidget);
    expect(find.text('Dive logged.'), findsOneWidget);
    expect(find.text('24 m · saved to your logbook'), findsOneWidget);

    // Plumb travel (1 s) then the 700 ms hold before it pops.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(find.text('BENTHYO · SOUNDING'), findsNothing);
  });

  testWidgets('reduced motion shows the final depth immediately',
      (tester) async {
    await tester.pumpWidget(_host(reduceMotion: true, depthM: 18));
    await tester.tap(find.text('save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Final depth is already drawn: no count-up.
    expect(find.text('18'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.text('Dive logged.'), findsNothing);
  });

  testWidgets('imperial sounding counts in feet', (tester) async {
    await tester.pumpWidget(
      _host(
        reduceMotion: true,
        depthM: 24,
        units: const Units(UnitSystem.imperial),
      ),
    );
    await tester.tap(find.text('save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('79'), findsOneWidget);
    expect(find.text('79 ft · saved to your logbook'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.text('Dive logged.'), findsNothing);
  });
}
