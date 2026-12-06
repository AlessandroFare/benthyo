import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:benthyo/core/widgets/benthyo_mark.dart';

void main() {
  testWidgets('the mark paints at the requested size', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: BenthyoMark(
              size: 56,
              color: Color(0xFF0F2238),
              accent: Color(0xFFFF7A55),
            ),
          ),
        ),
      ),
    );

    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(BenthyoMark),
        matching: find.byType(CustomPaint),
      ),
    );
    expect(paint.size, const Size(56, 56));
    expect(find.byType(BenthyoMark), findsOneWidget);
  });
}
