import 'package:benthyo/core/mascot/benthyo_mascot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Renders every mood of Nudi to a golden, so a drawing change is visible in
/// review. Run with: flutter test --update-goldens test/mascot_golden_test.dart
void main() {
  for (final mood in MascotMood.values) {
    testWidgets('Nudi · ${mood.name}', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 300));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: const Color(0xFFF2F7F8),
            body: Center(
              child: BenthyoMascot(
                mood: mood,
                width: 320,
                animate: false,
                showShadow: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      await expectLater(
        find.byType(BenthyoMascot),
        matchesGoldenFile('goldens/nudi_${mood.name}.png'),
      );
    });
  }
}