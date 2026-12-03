import 'package:benthyo/core/widgets/staggered_list_animation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// The list's two promises: a spacing that is a real gap, and reduced motion
/// that shows the rows at rest instead of sliding them in.
void main() {
  Widget list({double? spacing, bool reduceMotion = false}) {
    return MaterialApp(
      home: Builder(
        builder: (context) {
          final body = StaggeredListAnimation(
            spacing: spacing,
            children: const [
              SizedBox(key: Key('a'), height: 20),
              SizedBox(key: Key('b'), height: 20),
            ],
          );
          if (!reduceMotion) return Scaffold(body: body);
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: Scaffold(body: body),
          );
        },
      ),
    );
  }

  testWidgets('spacing is a real gap between items', (tester) async {
    await tester.pumpWidget(list(spacing: 12));
    await tester.pumpAndSettle();

    final gap = tester.getTopLeft(find.byKey(const Key('b'))).dy -
        tester.getBottomLeft(find.byKey(const Key('a'))).dy;
    expect(gap, 12);
  });

  testWidgets('reduced motion shows the rows at rest', (tester) async {
    await tester.pumpWidget(list(reduceMotion: true));
    await tester.pump();

    expect(tester.getTopLeft(find.byKey(const Key('a'))).dy, 0);
    expect(tester.getTopLeft(find.byKey(const Key('b'))).dy, 20);
  });
}
