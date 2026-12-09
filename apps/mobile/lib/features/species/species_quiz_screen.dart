import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/ui_kit.dart';

final quizSpeciesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];
  final data = await ref.watch(supabaseClientProvider).from('user_life_list').select(
        'species_id, species:species(id, scientific_name, common_name, image_url)',
      ).eq('user_id', user.id).limit(30);
  return (data as List).cast<Map<String, dynamic>>();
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

  void _nextQuestion(List<Map<String, dynamic>> pool) {
    if (pool.length < 4) return;
    final correct = pool[_rng.nextInt(pool.length)];
    final species = correct['species'] as Map<String, dynamic>?;
    if (species == null) return;

    final others = pool.where((e) => e['species_id'] != correct['species_id']).toList()
      ..shuffle(_rng);
    _choices = [species, ...others.take(3).map((e) => e['species'] as Map<String, dynamic>)]
      ..shuffle(_rng);

    setState(() {
      _question = species;
      _feedback = null;
      _round += 1;
    });
  }

  void _answer(Map<String, dynamic> choice) {
    final correct = _question!['id'] == choice['id'];
    setState(() {
      _feedback = correct ? 'Correct!' : 'It was ${_question!['common_name'] ?? _question!['scientific_name']}';
      if (correct) _score += 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final speciesAsync = ref.watch(quizSpeciesProvider);

    return Scaffold(
      body: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          MediaQuery.paddingOf(context).top + 16,
          20,
          20,
        ),
        child: AsyncValueWidget(
          value: speciesAsync,
          isEmpty: (items) => items.length < 4,
          empty: const Center(
            child: Text('Log at least 4 species in your life list to play.'),
          ),
          data: (pool) {
            if (_question == null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _nextQuestion(pool);
              });
            }

            final correct = _feedback == 'Correct!';
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                      fontFamily: 'Barlow Condensed',
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: inkOn(context),
                    ),
                  ),
                const SizedBox(height: 12),
                if (_question?['image_url'] != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: CachedNetworkImage(
                      imageUrl: _question!['image_url'] as String,
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => const SizedBox(height: 200),
                      errorWidget: (_, __, ___) => const SizedBox(
                        height: 200,
                        child: Icon(Icons.image_not_supported_outlined),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                ..._choices.map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: AppGhostButton(
                      label: c['common_name'] as String? ??
                          c['scientific_name'] as String,
                      onTap: _feedback != null ? null : () => _answer(c),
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
                              fontFamily: 'Barlow',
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
                    onTap: () => _nextQuestion(pool),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
