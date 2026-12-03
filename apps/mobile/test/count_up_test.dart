import 'package:benthyo/core/widgets/count_up.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// The stat count is a one-shot entrance, not a loop: it must start at zero,
/// land on the real number, and be skipped entirely for reduced motion.
void main() {
  Widget host(Widget child, {bool reduceMotion = false}) {
    return MaterialApp(
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: reduceMotion,
          ),
          child: Scaffold(body: Center(child: child)),
        ),
      ),
    );
  }

  testWidgets('counts from zero to the value', (tester) async {
    await tester.pumpWidget(host(const CountUp(value: 42)));

    expect(find.text('0'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 200));
    final mid = int.parse(tester.widget<Text>(find.byType(Text)).data!);
    expect(mid, greaterThan(0));
    expect(mid, lessThan(42));

    await tester.pumpAndSettle();
    expect(find.text('42'), findsOneWidget);
  });

  testWidgets('the suffix rides along', (tester) async {
    await tester.pumpWidget(
      host(const CountUp(value: 18, suffix: ' m')),
    );
    await tester.pumpAndSettle();
    expect(find.text('18 m'), findsOneWidget);
  });

  testWidgets('reduced motion shows the value at rest', (tester) async {
    await tester.pumpWidget(
      host(const CountUp(value: 42), reduceMotion: true),
    );

    expect(find.text('42'), findsOneWidget);
    expect(find.text('0'), findsNothing);
  });
}
