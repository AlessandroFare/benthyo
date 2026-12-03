import 'package:benthyo/core/mascot/benthyo_mascot.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Poking Nudi is an Easter egg: it must answer, and it must land back on its
/// resting frame so a golden or a layout never inherits the hop.
void main() {
  tearDown(() => BenthyoMascot.debugOnTickle = null);

  testWidgets('a poke answers and settles back to rest', (tester) async {
    var pokes = 0;
    BenthyoMascot.debugOnTickle = () => pokes++;

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: BenthyoMascot(width: 200, animate: false),
          ),
        ),
      ),
    );

    final art = find.descendant(
      of: find.byType(BenthyoMascot),
      matching: find.byType(CustomPaint),
    );
    final rest = tester.getRect(art);

    await tester.tap(find.byType(BenthyoMascot));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    expect(pokes, 1);
    // In the air: the drawing has left its resting box.
    expect(tester.getRect(art).top, lessThan(rest.top));

    await tester.pumpAndSettle();
    expect(tester.getRect(art), rest);
  });
}
