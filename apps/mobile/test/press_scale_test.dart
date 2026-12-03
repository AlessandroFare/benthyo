import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:benthyo/core/widgets/press_scale.dart';

/// The press feedback has two ways to answer: sink, or (reduced motion) dim.
/// Both must fire on the finger and clear on release, and neither may eat the
/// tap, since the surface underneath still needs it.
void main() {
  Widget host({required bool reduce}) {
    return MediaQuery(
      data: MediaQueryData(disableAnimations: reduce),
      child: MaterialApp(
        home: Scaffold(
          body: Center(
            child: PressScale(
              child: Container(
                key: const Key('surface'),
                width: 120,
                height: 60,
                color: Colors.teal,
              ),
            ),
          ),
        ),
      ),
    );
  }

  double scaleOf(WidgetTester tester) => tester
      .widget<AnimatedScale>(find.byType(AnimatedScale))
      .scale;

  double opacityOf(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(find.byType(AnimatedOpacity))
      .opacity;

  testWidgets('a finger sinks the surface and release lets it back',
      (tester) async {
    await tester.pumpWidget(host(reduce: false));
    expect(scaleOf(tester), 1);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('surface'))),
    );
    await tester.pump();
    expect(scaleOf(tester), lessThan(1));

    await gesture.up();
    await tester.pump();
    expect(scaleOf(tester), 1);
  });

  testWidgets('reduced motion dims instead of moving', (tester) async {
    await tester.pumpWidget(host(reduce: true));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('surface'))),
    );
    await tester.pump();
    expect(scaleOf(tester), 1);
    expect(opacityOf(tester), lessThan(1));

    await gesture.up();
    await tester.pump();
    expect(opacityOf(tester), 1);
  });
}