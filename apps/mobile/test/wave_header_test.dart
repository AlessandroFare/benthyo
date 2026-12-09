import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:benthyo/core/theme/app_theme.dart';
import 'package:benthyo/core/widgets/sparkline.dart';
import 'package:benthyo/core/widgets/wave_header.dart';

void main() {
  testWidgets('WaveHeader keeps its child and settles with reduced motion',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: WaveHeader(child: Text('Profile')),
          ),
        ),
      ),
    );

    expect(find.text('Profile'), findsOneWidget);
    expect(find.byType(WaveBand), findsOneWidget);
    // Reduced motion paints a still frame; pumping time must not throw.
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sparkline accepts an empty and a single value', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: Column(
            children: [
              Sparkline(values: []),
              Sparkline(values: [12]),
              Sparkline(values: [3, 9, 4, 14, 8]),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(Sparkline), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });
}
