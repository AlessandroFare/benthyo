import 'package:benthyo/core/icons/benthyo_icons.dart';
import 'package:benthyo/core/theme/app_theme.dart';
import 'package:benthyo/core/widgets/choice_cards.dart';
import 'package:benthyo/core/models/enums.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// The card grids as the log form draws them, at phone width and 25 px icons.
/// The glyph sheet shows the drawings; this sheet shows whether they still read
/// once they are small, grey and one of six in a row. Run with:
/// flutter test --update-goldens test/choice_cards_golden_test.dart
/// The production colours, without the Google Fonts lookup: the sheet exists to
/// judge shapes at 25 px, and text in the fallback face is close enough.
ThemeData _theme() {
  final base = ColorScheme.fromSeed(
    seedColor: AppColors.deep,
    brightness: Brightness.light,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: base.copyWith(
      primary: AppColors.deep,
      onPrimary: Colors.white,
      secondary: AppColors.signal,
      tertiary: AppColors.data,
      surface: AppColors.ground,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.ink2,
      outline: AppColors.rule,
      outlineVariant: AppColors.rule,
      primaryContainer: AppColors.water,
    ),
    scaffoldBackgroundColor: AppColors.ground,
    textTheme: Typography.material2021().black,
  );
}

void main() {
  testWidgets('the log form card grids read at phone size', (tester) async {
    tester.view.physicalSize = const Size(750, 2800);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                ChoiceCards<DiveType>(
                  title: 'Type of dive',
                  options: const [
                    ChoiceCardOption(
                      value: DiveType.scuba,
                      label: 'SCUBA',
                      glyph: BenthyoGlyph.diveScuba,
                    ),
                    ChoiceCardOption(
                      value: DiveType.snorkel,
                      label: 'SNORKEL',
                      glyph: BenthyoGlyph.diveSnorkel,
                    ),
                    ChoiceCardOption(
                      value: DiveType.freedive,
                      label: 'FREEDIVE',
                      glyph: BenthyoGlyph.diveFreedive,
                    ),
                  ],
                  selected: DiveType.scuba,
                  onSelected: (_) {},
                ),
                ChoiceCards<WaterEntry>(
                  title: 'Water entry',
                  noneLabel: 'NOT RECORDED',
                  onNone: () {},
                  options: const [
                    ChoiceCardOption(
                      value: WaterEntry.shore,
                      label: 'SHORE',
                      glyph: BenthyoGlyph.entryShore,
                    ),
                    ChoiceCardOption(
                      value: WaterEntry.boat,
                      label: 'BOAT',
                      glyph: BenthyoGlyph.entryBoat,
                    ),
                    ChoiceCardOption(
                      value: WaterEntry.liveaboard,
                      label: 'LIVEABOARD',
                      glyph: BenthyoGlyph.entryLiveaboard,
                    ),
                    ChoiceCardOption(
                      value: WaterEntry.other,
                      label: 'OTHER',
                      glyph: BenthyoGlyph.more,
                    ),
                  ],
                  selected: null,
                  onSelected: (_) {},
                ),
                ChoiceCards<SuitType>(
                  title: 'Exposure suit',
                  options: const [
                    ChoiceCardOption(
                      value: SuitType.none,
                      label: 'NONE',
                      glyph: BenthyoGlyph.none,
                    ),
                    ChoiceCardOption(
                      value: SuitType.shorty,
                      label: 'SHORTY',
                      glyph: BenthyoGlyph.suitShorty,
                    ),
                    ChoiceCardOption(
                      value: SuitType.wetsuit5mm,
                      label: '5 MM',
                      glyph: BenthyoGlyph.suitWetsuit,
                    ),
                    ChoiceCardOption(
                      value: SuitType.semidry,
                      label: 'SEMIDRY',
                      glyph: BenthyoGlyph.suitSemiDry,
                    ),
                    ChoiceCardOption(
                      value: SuitType.drysuit,
                      label: 'DRYSUIT',
                      glyph: BenthyoGlyph.suitDry,
                    ),
                  ],
                  selected: SuitType.wetsuit5mm,
                  onSelected: (_) {},
                ),
                ChoiceCards<GasMix>(
                  title: 'Gas mixture',
                  options: const [
                    ChoiceCardOption(
                      value: GasMix.air,
                      label: 'AIR',
                      glyph: BenthyoGlyph.gasAir,
                    ),
                    ChoiceCardOption(
                      value: GasMix.nitrox32,
                      label: 'NITROX 32',
                      glyph: BenthyoGlyph.gasNitrox,
                    ),
                    ChoiceCardOption(
                      value: GasMix.trimix,
                      label: 'TRIMIX',
                      glyph: BenthyoGlyph.gasTrimix,
                    ),
                    ChoiceCardOption(
                      value: GasMix.rebreather,
                      label: 'REBREATHER',
                      glyph: BenthyoGlyph.gasRebreather,
                    ),
                  ],
                  selected: GasMix.nitrox32,
                  onSelected: (_) {},
                ),
                ChoiceCards<CurrentStrength>(
                  title: 'Current',
                  options: const [
                    ChoiceCardOption(
                      value: CurrentStrength.none,
                      label: 'NONE',
                      glyph: BenthyoGlyph.none,
                    ),
                    ChoiceCardOption(
                      value: CurrentStrength.light,
                      label: 'LIGHT',
                      glyph: BenthyoGlyph.currentLight,
                    ),
                    ChoiceCardOption(
                      value: CurrentStrength.moderate,
                      label: 'MODERATE',
                      glyph: BenthyoGlyph.currentModerate,
                    ),
                    ChoiceCardOption(
                      value: CurrentStrength.strong,
                      label: 'STRONG',
                      glyph: BenthyoGlyph.currentStrong,
                    ),
                  ],
                  selected: CurrentStrength.moderate,
                  onSelected: (_) {},
                ),
                ChoiceCards<WeightFeel>(
                  title: 'Weight feel',
                  noneLabel: 'NOT RECORDED',
                  onNone: () {},
                  options: const [
                    ChoiceCardOption(
                      value: WeightFeel.light,
                      label: 'LIGHT',
                      glyph: BenthyoGlyph.weightLight,
                    ),
                    ChoiceCardOption(
                      value: WeightFeel.good,
                      label: 'GOOD',
                      glyph: BenthyoGlyph.weightGood,
                    ),
                    ChoiceCardOption(
                      value: WeightFeel.heavy,
                      label: 'HEAVY',
                      glyph: BenthyoGlyph.weightHeavy,
                    ),
                  ],
                  selected: WeightFeel.good,
                  onSelected: (_) {},
                ),
                ChoiceCards<int>(
                  title: 'How did it feel',
                  help: 'One word for the dive.',                  options: const [
                    ChoiceCardOption(
                      value: 1,
                      label: 'BRILLIANT',
                      glyph: BenthyoGlyph.feel1,
                    ),
                    ChoiceCardOption(
                      value: 2,
                      label: 'GOOD',
                      glyph: BenthyoGlyph.feel3,
                    ),
                    ChoiceCardOption(
                      value: 3,
                      label: 'OK',
                      glyph: BenthyoGlyph.feel4,
                    ),
                    ChoiceCardOption(
                      value: 4,
                      label: 'POOR',
                      glyph: BenthyoGlyph.feel6,
                    ),
                  ],
                  selected: 1,
                  onSelected: (_) {},
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // The selected card pops in; settle it so the sheet is not a frame of that
    // animation.
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(SingleChildScrollView),
      matchesGoldenFile('goldens/benthyo_cards.png'),
    );
  });
}
