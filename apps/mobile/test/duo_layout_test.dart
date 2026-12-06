import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:benthyo/core/widgets/app_scaffold.dart';
import 'package:benthyo/core/widgets/main_navigation.dart';

void main() {
  Future<bool> railFor(
    WidgetTester tester, {
    required Size size,
    required double rightInset,
  }) async {
    var rail = false;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: size,
          padding: EdgeInsets.only(right: rightInset),
        ),
        child: Builder(
          builder: (context) {
            rail = MainNavigationBar.useRail(context);
            return const SizedBox();
          },
        ),
      ),
    );
    return rail;
  }

  testWidgets('rail only beside the system column on a wide window',
      (tester) async {
    expect(
      await railFor(tester, size: const Size(951, 669), rightInset: 86),
      isTrue,
    );
    // Outer display: no room for a rail.
    expect(
      await railFor(tester, size: const Size(466, 678), rightInset: 86),
      isFalse,
    );
    // A regular iPhone in landscape has a small inset, not the Duo column.
    expect(
      await railFor(tester, size: const Size(844, 390), rightInset: 44),
      isFalse,
    );
  });

  testWidgets('the wide layout gives the body the page and the bar the column',
      (tester) async {
    tester.view.physicalSize = const Size(951, 669);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(right: 86);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: AppScaffold(
          body: SizedBox(key: Key('page')),
          bottomNavigationBar: SizedBox(key: Key('bar')),
        ),
      ),
    );

    final page = tester.getRect(find.byKey(const Key('page')));
    final bar = tester.getRect(find.byKey(const Key('bar')));
    // The page ends where the column begins; the bar lives in the column.
    expect(page.width, 951 - MainNavigationBar.railWidth(tester.element(find.byKey(const Key('page')))));
    expect(bar.left, moreOrLessEquals(page.right));
    expect(bar.width, moreOrLessEquals(88 + 86));
    expect(tester.takeException(), isNull);
  });
}
