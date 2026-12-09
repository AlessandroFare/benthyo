import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/sound/app_sound.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/async_value_widget.dart';
import '../../core/widgets/sound_toggles.dart';
import '../../core/widgets/ui_kit.dart';

final medicalTemplateProvider =
    FutureProvider<Map<String, dynamic>?>((ref) async {
  final res =
      await http.get(Uri.parse('${ApiConfig.baseUrl}/medical/template'));
  if (res.statusCode != 200) return null;
  final body = jsonDecode(res.body) as Map<String, dynamic>;
  return body['data'] as Map<String, dynamic>? ?? body;
});

class MedicalFormScreen extends ConsumerStatefulWidget {
  const MedicalFormScreen({super.key, this.tripId, this.operatorId});

  final String? tripId;
  final String? operatorId;

  @override
  ConsumerState<MedicalFormScreen> createState() => _MedicalFormScreenState();
}

class _MedicalFormScreenState extends ConsumerState<MedicalFormScreen> {
  final _nameController = TextEditingController();
  final Map<String, bool> _answers = {};
  bool _submitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit(String templateId, List<dynamic> questions) async {
    // Defence in depth: an unanswered question must never be sent as "no".
    // The button is already disabled in that state; this keeps a stale call
    // from signing a statement the diver never read.
    if (questions
        .any((q) => !_answers.containsKey((q as Map<String, dynamic>)['id']))) {
      return;
    }
    setState(() => _submitting = true);
    try {
      final token =
          ref.read(supabaseClientProvider).auth.currentSession?.accessToken;
      if (token == null) throw Exception('Sign in required');

      final answers = questions.map((q) {
        final map = q as Map<String, dynamic>;
        final id = map['id'] as String;
        return {'id': id, 'value': _answers[id]!};
      }).toList();

      final res = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/medical/submit'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'template_id': templateId,
          'signer_name': _nameController.text.trim(),
          if (widget.tripId != null) 'trip_id': widget.tripId,
          if (widget.operatorId != null) 'operator_id': widget.operatorId,
          'answers': answers,
        }),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception('Submit failed');
      }
      if (mounted) {
        AppSound.play(SoundMoment.success);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Medical form signed')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      debugPrint('medical submit failed: $e');
      if (mounted) {
        AppSound.play(SoundMoment.error);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "The form didn't go through. Your answers are still here — "
              'check your connection and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final templateAsync = ref.watch(medicalTemplateProvider);

    return Scaffold(
      body: AsyncValueWidget(
        value: templateAsync,
        onRetry: () => ref.invalidate(medicalTemplateProvider),
        data: (template) {
          if (template == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'The medical form is not available right now. Try again later.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 14.5,
                        color: ink2On(context),
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppGhostButton(
                      label: 'Try again',
                      icon: Icons.refresh,
                      expand: false,
                      onTap: () => ref.invalidate(medicalTemplateProvider),
                    ),
                  ],
                ),
              ),
            );
          }
          final questions = template['schema'] as List<dynamic>? ?? [];
          final hasYes = _answers.values.any((v) => v);
          // Every question answered, or the statement cannot be signed: an
          // untouched switch looks like "no" but means "not asked yet".
          final answeredCount = questions
              .where(
                (q) => _answers.containsKey(
                  (q as Map<String, dynamic>)['id'] as String,
                ),
              )
              .length;
          final allAnswered = answeredCount == questions.length;
          final canSubmit = !_submitting &&
              allAnswered &&
              _nameController.text.trim().length >= 2;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    16,
                    MediaQuery.paddingOf(context).top + 10,
                    16,
                    16,
                  ),
                  children: [
                    Row(
                      children: [
                        AppIconButton(
                          icon: Icons.arrow_back,
                          tooltip: 'Back',
                          onTap: () => Navigator.pop(context),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Kicker(
                            'Medical statement · RSTC',
                            color: kickerOn(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      template['title'] as String? ?? 'Medical statement',
                      style: TextStyle(
                        fontFamily: 'Barlow Condensed',
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        height: 1.02,
                        color: inkOn(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Answer honestly. Any "yes" means consult a dive doctor '
                      'before diving.',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 13.5,
                        height: 1.4,
                        color: ink2On(context),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _nameController,
                      // The submit button reads the controller text in build;
                      // without this it stays disabled until another setState.
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Full name',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 2,
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < questions.length; i++) ...[
                            if (i > 0)
                              Divider(height: 1, color: ruleOn(context)),
                            _MedicalQuestion(
                              text: (questions[i]
                                          as Map<String, dynamic>)['text']
                                      as String? ??
                                  (questions[i] as Map<String, dynamic>)['id']
                                      as String,
                              value: _answers[(questions[i]
                                          as Map<String, dynamic>)['id']
                                      as String] ??
                                  false,
                              answered: _answers.containsKey(
                                (questions[i] as Map<String, dynamic>)['id']
                                    as String,
                              ),
                              onChanged: (v) {
                                setState(() {
                                  _answers[(questions[i]
                                          as Map<String, dynamic>)['id']
                                      as String] = v;
                                });
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (hasYes) ...[
                      const SizedBox(height: 12),
                      Builder(
                        builder: (context) {
                          final dark =
                              Theme.of(context).brightness == Brightness.dark;
                          final bg = dark
                              ? AppColors.err.withValues(alpha: 0.26)
                              : AppColors.errBg;
                          final fg =
                              dark ? const Color(0xFFFFB4A2) : AppColors.err;
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.cta),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.medical_services_outlined,
                                  size: 20,
                                  color: fg,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'You answered yes to at least one question — '
                                    'see a dive doctor before diving.',
                                    style: TextStyle(
                                      fontFamily: 'Barlow',
                                      fontSize: 13,
                                      color: fg,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!allAnswered)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Answer every question to sign — '
                            '$answeredCount of ${questions.length} answered.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Barlow',
                              fontSize: 13,
                              color: ink3On(context),
                            ),
                          ),
                        ),
                      AppCta(
                        label: 'Sign & submit',
                        icon: Icons.check,
                        enabled: canSubmit,
                        onTap: () =>
                            _submit(template['id'] as String, questions),
                        child: _submitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MedicalQuestion extends StatelessWidget {
  const _MedicalQuestion({
    required this.text,
    required this.value,
    required this.answered,
    required this.onChanged,
  });

  final String text;
  final bool value;

  /// False until the diver touches this switch: an untouched switch must not
  /// read as an answered "no".
  final bool answered;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'Barlow',
                fontSize: 14.5,
                height: 1.35,
                color: !answered
                    ? ink3On(context)
                    : value
                        ? inkOn(context)
                        : ink2On(context),
              ),
            ),
          ),
          if (!answered) ...[
            const SizedBox(width: 8),
            Kicker('Answer', color: ink3On(context)),
          ],
          const SizedBox(width: 10),
          SoundSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
