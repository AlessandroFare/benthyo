import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:benthyo/core/theme/app_theme.dart';
import 'package:benthyo/core/widgets/ui_kit.dart';

void main() {
  testWidgets('AppIconButton hugs the start of a ListView', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: ListView(
            children: [
              AppIconButton(icon: Icons.arrow_back, onTap: () {}),
            ],
          ),
        ),
      ),
    );
    final icon = tester.getRect(find.byIcon(Icons.arrow_back));
    expect(icon.center.dx, lessThan(60));
  });
}
