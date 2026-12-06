import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:benthyo/core/models/site_climate.dart';
import 'package:benthyo/features/dive_sites/dive_sites_providers.dart';
import 'package:benthyo/features/dive_sites/widgets/site_climate_card.dart';

void main() {
  Map<String, dynamic> row(int month, num value) => {
        'month': month,
        'mean_sst_c': value,
      };

  test('sorts rows by month and finds the extremes', () {
    final climate = SiteClimate.fromRows([
      row(8, 27.4),
      row(1, 18.2),
      row(12, 20.1),
    ]);

    expect(climate.months.map((m) => m.month), [1, 8, 12]);
    expect(climate.forMonth(8)?.meanSstC, 27.4);
    expect(climate.warmest?.month, 8);
    expect(climate.coldest?.month, 1);
    expect(climate.forMonth(3), isNull);
    expect(climate.isNotEmpty, isTrue);
  });

  test('accepts an integer or a decimal from PostgREST', () {
    final climate = SiteClimate.fromRows([
      row(5, 21),
      row(6, 21.5),
    ]);
    expect(climate.forMonth(5)?.meanSstC, 21.0);
    expect(climate.forMonth(6)?.meanSstC, 21.5);
  });

  test('an empty answer stays empty rather than guessing', () {
    final climate = SiteClimate.fromRows([]);
    expect(climate.isEmpty, isTrue);
    expect(climate.warmest, isNull);
    expect(climate.coldest, isNull);
  });

  test('month names cover the twelve months', () {
    expect(SiteClimate.monthName(1), 'January');
    expect(SiteClimate.monthName(12), 'December');
    expect(SiteClimate.monthName(0), '');
  });

  testWidgets('the card shows the headline and names the model', (tester) async {
    final climate = SiteClimate.fromRows([row(1, 18.2), row(8, 27.4)]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          siteClimateProvider('site-1').overrideWith((ref) async => climate),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SiteClimateCard(siteId: 'site-1')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('SEA TEMPERATURE'), findsOneWidget);
    expect(find.text('27 °C'), findsOneWidget);
    expect(find.text('Yearly 18 °C to 27 °C'), findsOneWidget);
    expect(find.textContaining('Model, not a measurement'), findsOneWidget);
  });

  testWidgets('no climate data draws nothing at all', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          siteClimateProvider('site-1').overrideWith((ref) async => null),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SiteClimateCard(siteId: 'site-1')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('SEA TEMPERATURE'), findsNothing);
  });
}
