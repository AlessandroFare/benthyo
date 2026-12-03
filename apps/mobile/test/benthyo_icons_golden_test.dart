import 'package:benthyo/core/icons/benthyo_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every glyph on one sheet, in enum order, so a drawing change is visible in
/// review. Run with:
/// flutter test --update-goldens test/benthyo_icons_golden_test.dart
void main() {
  testWidgets('the glyph sheet paints every glyph', (tester) async {
    await tester.binding.setSurfaceSize(const Size(880, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: const Color(0xFFF2F7F8),
          body: Center(
            child: SizedBox(
              width: 792,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final glyph in BenthyoGlyph.values)
                    Container(
                      width: 72,
                      height: 72,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: BenthyoIcon(
                        glyph: glyph,
                        size: 40,
                        color: const Color(0xFF08262E),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    await expectLater(
      find.byType(Wrap),
      matchesGoldenFile('goldens/benthyo_glyphs.png'),
    );
  });
}
