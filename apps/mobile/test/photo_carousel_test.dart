import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:benthyo/core/widgets/photo_carousel.dart';

Widget _host(List<String> urls, {ValueChanged<int>? onPageChanged}) {
  return MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 300,
        height: 200,
        child: PhotoCarousel(
          urls: urls,
          onPageChanged: onPageChanged,
          // No network in tests: the page body is the URL itself.
          itemBuilder: (context, index, url) => Text(url),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('single photo degrades: no dots, no arrows', (tester) async {
    await tester.pumpWidget(_host(const ['https://x/only.jpg']));
    await tester.pump();

    expect(find.text('https://x/only.jpg'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left), findsNothing);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
  });

  testWidgets('empty list renders nothing', (tester) async {
    await tester.pumpWidget(_host(const []));
    await tester.pump();

    expect(find.textContaining('https://'), findsNothing);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
  });

  testWidgets('multi photo swipes and reports the page', (tester) async {
    final pages = <int>[];
    await tester.pumpWidget(
      _host(
        const ['https://x/1.jpg', 'https://x/2.jpg', 'https://x/3.jpg'],
        onPageChanged: pages.add,
      ),
    );
    await tester.pump();

    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();

    expect(pages, contains(1));
    expect(find.text('https://x/2.jpg'), findsOneWidget);
  });
}
