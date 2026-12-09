import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/ui_kit.dart';

/// One entry of the field reference: the name, what it means, and how the
/// gesture or knot is made.
class _Signal {
  const _Signal({required this.name, required this.meaning, required this.how});

  final String name;
  final String meaning;
  final String how;
}

const _scuba = [
  _Signal(
    name: 'Okay? Or Okay',
    meaning: 'Asks a diver if they are OK, or answers yes.',
    how: 'Thumb and index finger make a ring, the other fingers extended. '
        'Under water it is also a question: "are you OK?"',
  ),
  _Signal(
    name: 'Okay at the surface (1 hand)',
    meaning: 'The surface answer: I am fine.',
    how: 'One hand flat on top of the head.',
  ),
  _Signal(
    name: 'Okay at the surface (2 hands)',
    meaning: 'The surface answer, more emphatic.',
    how: 'Both hands flat on top of the head.',
  ),
  _Signal(
    name: 'Out of air',
    meaning: 'I have no air left, I need yours now.',
    how: 'A finger or a flat hand across the throat.',
  ),
  _Signal(
    name: 'Share air',
    meaning: 'Give me your octopus.',
    how: 'Point at your mouth, then at the buddy\'s alternate regulator.',
  ),
  _Signal(
    name: 'Low on air',
    meaning: 'I am at the reserve.',
    how: 'Fist to the chest, repeated several times.',
  ),
  _Signal(
    name: 'How much air do you have?',
    meaning: 'Show me your pressure.',
    how: 'Tap the chest, or hold a hand flat and tap it with the other. '
        'Agree before the dive how you will show PSI or BAR.',
  ),
  _Signal(
    name: 'Slow down, calm down',
    meaning: 'Slow the pace, breathe.',
    how: 'Flat hand, palm down, moving slowly up and down.',
  ),
  _Signal(
    name: 'Something\'s wrong',
    meaning: 'Not OK, there is a problem.',
    how: 'Flat hand, palm down, rocking side to side.',
  ),
  _Signal(
    name: 'Stop',
    meaning: 'Stop and look at me.',
    how: 'Flat palm facing the buddy, still.',
  ),
  _Signal(
    name: 'Turn the dive, go back',
    meaning: 'Time to head back.',
    how: 'Index finger circling, then pointing back over the shoulder.',
  ),
  _Signal(
    name: 'Watch me',
    meaning: 'Look at what I am doing.',
    how: 'Point at your eyes, then at yourself.',
  ),
  _Signal(
    name: 'Which way?',
    meaning: 'Which direction do we go?',
    how: 'Fist with the thumb out, rotating slowly like a compass.',
  ),
  _Signal(
    name: 'You lead, I\'ll follow',
    meaning: 'Go ahead, I am behind you.',
    how: 'Point at the buddy, then at yourself.',
  ),
  _Signal(
    name: 'Go up',
    meaning: 'Ascend, end the dive or rise a little.',
    how: 'Thumbs up.',
  ),
  _Signal(
    name: 'Down, descend',
    meaning: 'Go deeper.',
    how: 'Thumbs down.',
  ),
  _Signal(
    name: 'Ears not clearing',
    meaning: 'Something is wrong with my ears.',
    how: 'Point at the ear, hand wiggling.',
  ),
  _Signal(
    name: 'I\'m cold',
    meaning: 'The diver is cold.',
    how: 'Arms crossed, hands hugging the opposite shoulders.',
  ),
  _Signal(
    name: 'Breathe',
    meaning: 'Breathe in and out, relax.',
    how: 'Hand moving towards and away from the mouth. Often follows '
        '"slow down, calm down".',
  ),
  _Signal(
    name: 'Come here',
    meaning: 'Come over to me.',
    how: 'Palm up, fingers beckoning.',
  ),
  _Signal(
    name: 'Get with your buddy',
    meaning: 'Get closer to your buddy.',
    how: 'Two fists together, or beckon the buddy in.',
  ),
  _Signal(
    name: 'Hold hands',
    meaning: 'Hold hands, for a buddy pair or a group.',
    how: 'Clasp your own hands together.',
  ),
  _Signal(
    name: 'Boat',
    meaning: 'The boat, or which way it is.',
    how: 'Both palms up forming a hull, used with "which way?".',
  ),
  _Signal(
    name: 'Danger, hazard',
    meaning: 'Something there can hurt you.',
    how: 'A fist with the other forearm crossing in front of the body. '
        'Usually after pointing at the thing.',
  ),
  _Signal(
    name: 'Distress',
    meaning: 'Above water: I need help.',
    how: 'Both arms raised over the head, waving.',
  ),
];

const _knots = [
  _Signal(
    name: 'Bowline Knot',
    meaning: 'A fixed loop that will not slip or jam.',
    how: 'A small loop in the standing end, the working end up through it, '
        'around the standing line and back down through the loop: '
        'rabbit out of the hole, around the tree, back in the hole.',
  ),
  _Signal(
    name: 'Slipknot Bowline',
    meaning: 'A bowline you can untie after it has been loaded.',
    how: 'A bowline finished with a bight pushed through the loop instead '
        'of the end, so pulling the bight releases it.',
  ),
  _Signal(
    name: 'Clove Hitch',
    meaning: 'Tie a line to a post or rail fast.',
    how: 'Two turns around the same object, the second crossing over the '
        'first and tucked under.',
  ),
  _Signal(
    name: 'Two Half Hitches Knot',
    meaning: 'Secure a line under load, easy to undo.',
    how: 'Round and through, then round and through again, both in the '
        'same direction.',
  ),
  _Signal(
    name: 'Taut-Line Hitch',
    meaning: 'An adjustable loop that holds under tension.',
    how: 'Two half hitches around the standing part, the line inside the '
        'second turn so it can slide when you pull.',
  ),
  _Signal(
    name: 'Trucker\'s Hitch',
    meaning: 'A ratchet: a 3:1 pull to tension a line.',
    how: 'A loop in the middle of the line, the end through it and back, '
        'then finish with two half hitches.',
  ),
  _Signal(
    name: 'Figure 8 Knot',
    meaning: 'A stopper knot at the end of a line.',
    how: 'A loop, the end around the standing line and back through it: '
        'an 8 shape.',
  ),
  _Signal(
    name: 'Figure 8 Loop',
    meaning: 'A secure loop that bears load well.',
    how: 'A doubled figure 8: a bight instead of the end, retraced.',
  ),
  _Signal(
    name: 'Sheet Bend',
    meaning: 'Join two ropes of different thickness.',
    how: 'A bight in the thick rope, the thin one up through it, around '
        'both legs and under itself.',
  ),
  _Signal(
    name: 'Cinching Line Wrap',
    meaning: 'Grip a line or a hose so it cannot slip.',
    how: 'Several tight wraps around the bundle, each crossing the last, '
        'finished with a half hitch.',
  ),
];

const _species = [
  _Signal(
    name: 'Shark',
    meaning: 'Shark seen.',
    how: 'A flat hand on top of the head, like a dorsal fin.',
  ),
  _Signal(
    name: 'Turtle',
    meaning: 'Turtle seen.',
    how: 'One flat hand over the other, thumbs out moving like flippers.',
  ),
  _Signal(
    name: 'Ray',
    meaning: 'Ray or eagle ray.',
    how: 'Both hands flapping gently like wings.',
  ),
  _Signal(
    name: 'Octopus',
    meaning: 'Octopus seen.',
    how: 'Hand spread, fingers wiggling downward.',
  ),
  _Signal(
    name: 'Squid',
    meaning: 'Squid or cuttlefish.',
    how: 'Fingers together, pointing forward, undulating.',
  ),
  _Signal(
    name: 'Moray / eel',
    meaning: 'An eel in its hole.',
    how: 'Hand snaking forward out of the fist.',
  ),
  _Signal(
    name: 'Lobster',
    meaning: 'Lobster seen.',
    how: 'Index and middle fingers up like antennae, the rest curled.',
  ),
  _Signal(
    name: 'Crab',
    meaning: 'Crab seen.',
    how: 'Fingers pinching like claws, sideways.',
  ),
  _Signal(
    name: 'Seahorse',
    meaning: 'Seahorse seen.',
    how: 'A hooked index finger, bobbing.',
  ),
  _Signal(
    name: 'Nudibranch',
    meaning: 'A small critter worth pointing at.',
    how: 'Point at it, then pinch thumb and index to show the size.',
  ),
  _Signal(
    name: 'Jellyfish',
    meaning: 'Jellyfish, keep clear.',
    how: 'Fingers dangling down below a rounded palm.',
  ),
  _Signal(
    name: 'Dolphin',
    meaning: 'Dolphin or whale seen.',
    how: 'A cupped hand arcing over the other, like a fin breaking the '
        'surface.',
  ),
];

/// A field reference of the signals divers actually use - hand signals for
/// the dive, knots for the line, and the quick species gestures - grouped and
/// readable before the boat leaves.
class DiveSignalsScreen extends StatefulWidget {
  const DiveSignalsScreen({super.key});

  @override
  State<DiveSignalsScreen> createState() => _DiveSignalsScreenState();
}

class _DiveSignalsScreenState extends State<DiveSignalsScreen> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<_Signal> _filter(List<_Signal> list) {
    if (_query.isEmpty) return list;
    return [
      for (final signal in list)
        if ('${signal.name} ${signal.meaning} ${signal.how}'
            .toLowerCase()
            .contains(_query))
          signal,
    ];
  }

  void _section(
    List<Widget> out,
    String title,
    String kicker,
    List<_Signal> all,
  ) {
    final filtered = _filter(all);
    if (filtered.isEmpty) return;
    out
      ..add(const SizedBox(height: 12))
      ..add(
        SectionTitle(
          title,
          kicker: kicker,
          trailing: Kicker('${filtered.length}', color: ink3On(context)),
        ),
      )
      ..add(const SizedBox(height: 10));
    for (var i = 0; i < filtered.length; i++) {
      out.add(_SignalCard(signal: filtered[i], index: i + 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final sections = <Widget>[];
    _section(sections, 'Hand signals', 'Under water', _scuba);
    _section(sections, 'Knots', 'For the line', _knots);
    _section(sections, 'Marine life', 'Point, then gesture', _species);

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          MediaQuery.paddingOf(context).top + 12,
          16,
          BottomPadding.of(context, minimum: AppSpacing.xl),
        ),
        children: [
          PageHeader(
            kicker: 'Reference',
            title: 'Dive signals',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/profile'),
          ).enter(context),
          const SizedBox(height: 14),
          Text(
            'The gestures you will see on the boat. Practise them before '
            'the dive: under water nobody can talk.',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 14,
              height: 1.45,
              color: ink2On(context),
            ),
          ),
          const SizedBox(height: 14),
          AppField(
            controller: _controller,
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
            icon: Icons.search,
            placeholder: 'Search a signal, a knot, an animal…',
            chevron: false,
            trailing: _query.isEmpty
                ? null
                : GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      _controller.clear();
                      setState(() => _query = '');
                    },
                    child: Icon(Icons.close, size: 18, color: ink3On(context)),
                  ),
          ),
          if (sections.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Text(
                'Nothing matches "$_query".',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14,
                  color: ink2On(context),
                ),
              ),
            )
          else
            ...sections,
          const SizedBox(height: 6),
          Text(
            'Point at the animal first, then make the gesture: it tells the '
            'buddy what to look for.',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 12,
              height: 1.4,
              color: ink3On(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _SignalCard extends StatelessWidget {
  const _SignalCard({required this.signal, required this.index});

  final _Signal signal;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // A number, not an icon: a gesture has no honest glyph, and a
            // wrong one reads worse than none. It is a field-guide index.
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: insetOn(context),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                index.toString().padLeft(2, '0'),
                style: TextStyle(
                  fontFamily: monoFont,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.secondary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    signal.name,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: inkOn(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    signal.meaning,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 13,
                      color: ink2On(context),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    signal.how,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12.5,
                      height: 1.35,
                      color: ink3On(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
