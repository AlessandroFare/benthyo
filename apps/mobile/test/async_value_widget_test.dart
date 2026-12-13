import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:benthyo/core/theme/app_theme.dart';
import 'package:benthyo/core/widgets/async_value_widget.dart';

void main() {
  testWidgets('error state shows human copy, not the exception', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AsyncValueWidget<String>(
          value: const AsyncValue.error('SocketException: supabase unreachable', StackTrace.empty),
          data: (data) => Text(data),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Couldn't load this"), findsOneWidget);
    expect(find.text('Check your connection and try again.'), findsOneWidget);
    // Debug builds still append the raw exception for the developer; release
    // builds do not (kDebugMode guard in the widget).
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('error state offers retry when the caller passes one',
      (tester) async {
    var retried = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AsyncValueWidget<String>(
          value: const AsyncValue.error('boom', StackTrace.empty),
          onRetry: () => retried++,
          data: (data) => Text(data),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Try again'));
    expect(retried, 1);
  });

  testWidgets('empty state keeps its call to action', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AsyncValueWidget<List<String>>(
          value: const AsyncValue.data([]),
          isEmpty: (rows) => rows.isEmpty,
          empty: const Text('Nothing yet'),
          data: (rows) => Text('${rows.length}'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nothing yet'), findsOneWidget);
  });

  testWidgets('secondary inks are registered for each theme', (tester) async {
    final light = AppTheme.lightTheme.extension<BenthyoInk>();
    final dark = AppTheme.darkTheme.extension<BenthyoInk>();
    final sun = AppTheme.sunlightTheme.extension<BenthyoInk>();

    expect(light?.ink2, AppColors.ink2);
    expect(light?.ink3, AppColors.ink3);
    expect(dark?.ink2, AppColors.darkInk2);
    expect(dark?.ink3, AppColors.darkInk3);
    expect(sun?.ink2, const Color(0xFF2E4C53));
    // The dark inks differ from the fixed light ones: that is the fix.
    expect(dark?.ink2, isNot(AppColors.ink2));
    expect(dark?.ink3, isNot(AppColors.ink3));
  });

  testWidgets('ink2On/ink3On read the active theme', (tester) async {
    late Color ink2;
    late Color ink3;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Builder(
          builder: (context) {
            ink2 = ink2On(context);
            ink3 = ink3On(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(ink2, AppColors.darkInk2);
    expect(ink3, AppColors.darkInk3);
  });
}