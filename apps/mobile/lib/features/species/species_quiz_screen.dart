import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/ui_kit.dart';
import 'species_photo_frame.dart';

const _speciesColumns =
    'id, scientific_name, common_name, image_url, family, order_name, '
    'class_name';

/// Species in the user's life list, with the taxonomy needed to pick fair
/// distractors (never a crab next to a fish).
final quizSpeciesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];
  final data = await ref
      .watch(supabaseClientProvider)
      .from('user_life_list')
      .select('species_id, species:species($_speciesColumns)')
      .eq('user_id', user.id)
      .limit(50);
  return (data as List)
      .cast<Map<String, dynamic>>()
      .where((e) => e['species'] != null)
      .toList();
});

/// Lookalike bank: catalogue species sharing a family, order or class with the
/// life list, only rows with a photo of their own. The quiz asks "which
/// species is this?" so every choice must be plausibly the same animal; the
/// tiers widen only when the closer one cannot fill three choices.
final quizBankProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final pool = await ref.watch(quizSpeciesProvider.future);
  final species = pool.map((e) => e['species'] as Map<String, dynamic>).toList();

  Set<String> tier(String field) => species
      .map((s) => s[field] as String?)
      .whereType<String>()
      .toSet();

  final filters = [
    for (final (field, values) in [
      ('family', tier('family')),
      ('order_name', tier('order_name')),
      ('class_name', tier('class_name')),
    ])
      if (values.isNotEmpty) '$field.in.(${values.join(',')})',
  ];
  if (filters.isEmpty) return [];

  final data = await ref
      .watch(supabaseClientProvider)
      .from('species')
      .select(_speciesColumns)
      .or(filters.join(','))
      .not('image_url', 'is', null)
      .limit(800);
  return (data as List).cast<Map<String, dynamic>>();
});

/// Pool + bank loaded together: the first question can only be built once
/// both are in memory.
final quizGameProvider = FutureProvider<
    ({List<Map<String, dynamic>> pool, List<Map<String, dynamic>> bank})>((ref) async {
  final pool = await ref.watch(quizSpeciesProvider.future);
  final bank = await ref.watch(quizBankProvider.future);
  return (pool: pool, bank: bank);
});

class SpeciesQuizScreen extends ConsumerStatefulWidget {
  const SpeciesQuizScreen({super.key});

  @override
  ConsumerState<SpeciesQuizScreen> createState() => _SpeciesQuizScreenState();
}

class _SpeciesQuizScreenState extends ConsumerState<SpeciesQuizScreen> {
  final _rng = Random();
  int _score = 0;
  int _round = 0;
  Map<String, dynamic>? _question;
  List<Map<String, dynamic>> _choices = [];
  String? _feedback;
  bool _answered = false;
  bool _exhausted = false;

  /// Distractors at the closest taxonomic tier available: same family first,
  /// then order, then class. Each tier is only used to top up the previous.
  List<Map<String, dynamic>> _distractorsFor(
    Map<String, dynamic> correct,
    List<Map<String, dynamic>> bank,
  ) {
    final taken = <String>{correct['id'] as String};
    final picked = <Map<String, dynamic>>[];
    for (final field in ['family', 'order_name', 'class_name']) {
      final value = correct[field] as String?;
      if (value == null) continue;
      final tier = bank
          .where((s) => s[field] == value && s['image_url'] != null)
          .toList()
        ..shuffle(_rng);
      for (final candidate in tier) {
        if (picked.length >= 3) return picked;
        if (taken.add(candidate['id'] as String)) picked.add(candidate);
      }
      if (picked.length >= 3) return picked;
    }
    return picked;
  }

  void _nextQuestion(
    List<Map<String, dynamic>> pool,
    List<Map<String, dynamic>> bank,
  ) {
    // Only species with their own photo can be the answer, otherwise the
    // screen shows a lookalike and the question would be unfair.
    final candidates = pool
        .map((e) => e['species'] as Map<String, dynamic>)
        .where((s) => s['image_url'] != null)
        .toList()
      ..shuffle(_rng);
    for (final correct in candidates) {
      final distractors = _distractorsFor(correct, bank);
      if (distractors.length < 3) continue;
      setState(() {
        _question = correct;
        _choices = [correct, ...distractors]..shuffle(_rng);
        _feedback = null;
        _answered = false;
        _exhausted = false;
        _round += 1;
      });
      return;
    }
    setState(() {
      _exhausted = true;
      _question = null;
      _choices = [];
      _feedback = null;
      _answered = true;
    });
  }

  /// Common name when the catalogue has one, otherwise the scientific name.
  static String _label(Map<String, dynamic> species) {
    final common = (species['common_name'] as String?)?.trim();
    return common == null || common.isEmpty
        ? species['scientific_name'] as String
        : common;
  }

  void _answer(Map<String, dynamic> choice) {
    if (_answered) return;
    final correct = _question!['id'] == choice['id'];
    setState(() {
      _answered = true;
      _feedback =
          correct ? 'Correct!' : 'It was ${_label(_question!)}';
      if (correct) _score += 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final gameAsync = ref.watch(quizGameProvider);

    return Scaffold(
      body: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          MediaQuery.paddingOf(context).top + 16,
          20,
          BottomPadding.of(context, minimum: 20),
        ),
        child: AsyncValueWidget(
          value: gameAsync,
          isEmpty: (game) => game.pool.length < 4 || game.bank.isEmpty,
          empty: const Center(
            child: Text(
              'Log a few more species (at least 4) to play: the quiz needs '
              'related species with photos.',
              textAlign: TextAlign.center,
            ),
          ),
          data: (game) {
            if (_question == null && !_exhausted) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _nextQuestion(game.pool, game.bank);
              });
            }

            final correct = _feedback == 'Correct!';
            return ListView(
              padding: EdgeInsets.zero,
              children: [
                PageHeader(
                  kicker: 'Species',
                  title: 'Species quiz',
                  onBack: () => context.pop(),
                  actions: [
                    AppBadge(
                      label: '$_score / $_round',
                      icon: Icons.star_outline,
                    ),
                  ],
                ).enter(context),
                const SizedBox(height: 20),
                if (_question != null)
                  Text(
                    'Which species is this?',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: inkOn(context),
                    ),
                  ),
                const SizedBox(height: 12),
                if (_question?['image_url'] != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: SizedBox(
                      height: 200,
                      width: double.infinity,
                      child: SpeciesPhotoFrame(
                        imageUrl: _question!['image_url'] as String,
                        blurBackdrop: false,
                        fallback: const Icon(Icons.image_not_supported_outlined),
                      ),
                    ),
                  ),
                if (_exhausted) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Not enough related species with photos yet — log a few '
                    'more dives and come back.',
                    style: TextStyle(fontSize: 14, color: ink2On(context)),
                  ),
                ],
                const SizedBox(height: 16),
                ..._choices.map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: AppGhostButton(
                      label: _label(c),
                      onTap: _answered ? null : () => _answer(c),
                    ),
                  ),
                ),
                if (_feedback != null) ...[
                  AppCard(
                    color: correct ? AppColors.okBg : AppColors.errBg,
                    child: Row(
                      children: [
                        Icon(
                          correct ? Icons.check_circle : Icons.cancel,
                          size: 20,
                          color: correct ? AppColors.ok : AppColors.err,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _feedback!,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: correct ? AppColors.ok : AppColors.err,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppCta(
                    label: 'Next',
                    deep: true,
                    onTap: () => _nextQuestion(game.pool, game.bank),
                  ),
                ],
                const SizedBox(height: 8),
              ],
            );
          },
        ),
      ),
    );
  }
}
