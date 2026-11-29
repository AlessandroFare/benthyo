import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:benthyo/core/theme/app_theme.dart';
import 'package:benthyo/core/widgets/choice_cards.dart';

Widget _host(Widget child) => MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  testWidgets('ChoiceCards picks a value, and the none card clears it',
      (tester) async {
    String? picked;
    var noneTaps = 0;

    await tester.pumpWidget(_host(ChoiceCards<String>(
      title: 'Current',
      noneLabel: 'Not recorded',
      selected: null,
      onNone: () => noneTaps++,
      options: const [
        ChoiceCardOption(value: 'light', label: 'Light', icon: Icons.waves),
        ChoiceCardOption(value: 'strong', label: 'Strong', icon: Icons.waves),
      ],
      onSelected: (value) => picked = value,
    )));

    await tester.tap(find.text('STRONG'));
    expect(picked, 'strong');

    await tester.tap(find.text('NOT RECORDED'));
    expect(noneTaps, 1);
    // Clearing goes through onNone, never through onSelected.
    expect(picked, 'strong');
  });

  testWidgets('ValueCards shows the value and opens its picker',
      (tester) async {
    var taps = 0;

    await tester.pumpWidget(_host(ValueCards(options: [
      ValueCardOption(
        label: 'Visibility',
        value: '15 m',
        icon: Icons.visibility,
        onTap: () => taps++,
      ),
    ])));

    expect(find.text('15 m'), findsOneWidget);
    await tester.tap(find.text('VISIBILITY'));
    expect(taps, 1);
  });
}