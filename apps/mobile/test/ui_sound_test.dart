import 'package:benthyo/core/icons/benthyo_icons.dart';
import 'package:benthyo/core/sound/app_sound.dart';
import 'package:benthyo/core/sound/sheet_sound_observer.dart';
import 'package:benthyo/core/sound/tap_sound_region.dart';
import 'package:benthyo/core/widgets/choice_cards.dart';
import 'package:benthyo/core/widgets/ocean_card.dart';
import 'package:benthyo/core/widgets/sound_toggles.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Audio and haptics cannot be heard in a widget test, so these assert the
/// calls the app would make ([AppSound.debugOnPlay]).
void main() {
  late List<SoundMoment> played;

  setUp(() {
    played = <SoundMoment>[];
    AppSound.debugOnPlay = played.add;
  });
  tearDown(() => AppSound.debugOnPlay = null);

  testWidgets('a tapped OceanCard plays the tap moment once, via the region',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => TapSoundRegion(child: child!),
        home: Scaffold(
          body: OceanCard(onTap: () {}, child: const Text('card')),
        ),
      ),
    );

    await tester.tap(find.text('card'));
    await tester.pump();

    // Exactly once: the card's own GestureDetector is caught by the region, so
    // the card must not also play it (that was the double-play).
    expect(played, [SoundMoment.tap]);
  });

  testWidgets('a modal sheet plays the open moment', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [SheetSoundObserver()],
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (_) => const SizedBox(height: 100),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(played, contains(SoundMoment.open));
  });

  testWidgets('a marked toggle plays the toggle moment and not the tap',
      (tester) async {
    var value = false;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => TapSoundRegion(child: child!),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => MetaData(
              metaData: const SoundToggleMarker(),
              child: SwitchListTile(
                title: const Text('question'),
                value: value,
                onChanged: (v) {
                  AppSound.play(SoundMoment.toggle);
                  setState(() => value = v);
                },
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('question'));
    await tester.pump();

    expect(played, [SoundMoment.toggle]);
  });

  testWidgets('a Material button plays the tap moment through the region',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => TapSoundRegion(child: child!),
        home: Scaffold(
          body: ElevatedButton(onPressed: () {}, child: const Text('press')),
        ),
      ),
    );

    await tester.tap(find.text('press'));
    await tester.pump();

    expect(played, [SoundMoment.tap]);
  });

  testWidgets('a drag stays silent', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => TapSoundRegion(child: child!),
        home: Scaffold(
          body: ElevatedButton(onPressed: () {}, child: const Text('press')),
        ),
      ),
    );

    await tester.drag(find.text('press'), const Offset(0, 40));
    await tester.pump();

    expect(played, isEmpty);
  });

  testWidgets('a select control plays the toggle moment, not the tap',
      (tester) async {
    var value = 'a';
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => TapSoundRegion(child: child!),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SoundToggleRegion(
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'a', label: Text('A')),
                  ButtonSegment(value: 'b', label: Text('B')),
                ],
                selected: {value},
                onSelectionChanged: (set) {
                  AppSound.play(SoundMoment.toggle);
                  setState(() => value = set.first);
                },
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('B'));
    await tester.pump();

    expect(played, [SoundMoment.toggle]);
  });

  testWidgets('a bare GestureDetector plays the tap moment through the region',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => TapSoundRegion(child: child!),
        home: Scaffold(
          body: GestureDetector(
            onTap: () {},
            child: const SizedBox(
              width: 200,
              height: 200,
              child: Center(child: Text('hit')),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('hit'));
    await tester.pump();

    expect(played, [SoundMoment.tap]);
  });

  testWidgets('a ChoiceCards card plays the toggle moment, not the tap',
      (tester) async {
    var value = 'reef';
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => TapSoundRegion(child: child!),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ChoiceCards<String>(
              title: 'Kind',
              options: const [
                ChoiceCardOption(
                  value: 'reef',
                  label: 'Reef',
                  glyph: BenthyoGlyph.ocean,
                ),
                ChoiceCardOption(
                  value: 'wreck',
                  label: 'Wreck',
                  glyph: BenthyoGlyph.entryBoat,
                ),
              ],
              selected: value,
              onSelected: (v) => setState(() => value = v),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('WRECK'));
    await tester.pump();

    expect(played, [SoundMoment.toggle]);
  });

  testWidgets('SoundSwitch applies the change before it plays', (tester) async {
    // The Sounds switch sets the enable flag inside onChanged; playing after it
    // is what makes the click that confirms turning sound on audible.
    final order = <String>[];
    AppSound.debugOnPlay = (_) => order.add('play');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SoundSwitch(value: false, onChanged: (_) => order.add('change')),
        ),
      ),
    );

    await tester.tap(find.byType(Switch));
    await tester.pump();

    expect(order, ['change', 'play']);
  });
}
