import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/phones/phone_input_formatter.dart';
import '../../core/sound/app_sound.dart';
import '../../core/widgets/app_messenger.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui_kit.dart';
import 'operator_claim_providers.dart';
import 'operators_providers.dart';

/// Ask to manage a centre that is already listed. The claim is reviewed before
/// it grants anything, so the form collects what a moderator needs to check it.
class OperatorClaimScreen extends ConsumerStatefulWidget {
  const OperatorClaimScreen({super.key, required this.operatorId});

  final String operatorId;

  @override
  ConsumerState<OperatorClaimScreen> createState() =>
      _OperatorClaimScreenState();
}

class _OperatorClaimScreenState extends ConsumerState<OperatorClaimScreen> {
  final _formKey = GlobalKey<FormState>();
  final _role = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _evidence = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _email.text = ref.read(supabaseClientProvider).auth.currentUser?.email ?? '';
  }

  @override
  void dispose() {
    _role.dispose();
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _evidence.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _sending = true);
    try {
      await ref.read(operatorClaimsRepositoryProvider).submit(
            operatorId: widget.operatorId,
            roleTitle: _role.text.trim(),
            fullName: _name.text.trim().isEmpty ? null : _name.text.trim(),
            email: _email.text.trim().isEmpty ? null : _email.text.trim(),
            phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
            evidence:
                _evidence.text.trim().isEmpty ? null : _evidence.text.trim(),
          );
      ref.invalidate(myOperatorClaimProvider(widget.operatorId));
      if (mounted) {
        AppSound.play(SoundMoment.success);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Claim sent for review.')),
        );
        context.pop();
      }
    } catch (e) {
      setState(() => _sending = false);
      if (mounted) {
        AppMessenger.error(
          context,
          "Couldn't send the claim. Check your connection and try again.",
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final operatorName =
        ref.watch(operatorProvider(widget.operatorId)).valueOrNull?.name;

    return Scaffold(
      body: AutofillGroup(
        onDisposeAction: AutofillContextAction.cancel,
        child: Form(
          key: _formKey,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + 12,
              16,
              BottomPadding.of(context, minimum: AppSpacing.xl),
            ),
            children: [
              PageHeader(
                kicker: 'Dive centre',
                title: 'Claim this listing',
                onBack: () => context.canPop()
                    ? context.pop()
                    : context.go('/operators'),
              ).enter(context),
              const SizedBox(height: 18),
              AppCard(
                color: insetOn(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      operatorName == null
                          ? 'Ask to manage this dive centre. A moderator '
                              'checks every claim before access is granted.'
                          : 'Ask to manage $operatorName. A moderator checks '
                              'every claim before access is granted.',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 14,
                        height: 1.45,
                        color: inkOn(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Free while Benthyo is in launch: no listing fee, no '
                      'commission. Divers book and pay the centre directly.',
                      style: TextStyle(
                        fontFamily: 'Barlow',
                        fontSize: 13,
                        height: 1.45,
                        color: ink2On(context),
                      ),
                    ),
                  ],
                ),
              ).enter(context, order: 1),
              const SizedBox(height: 20),
              TextFormField(
                controller: _role,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Your role at the centre',
                  hintText: 'Owner, manager, instructor...',
                ),
                validator: (v) =>
                    (v == null || v.trim().length < 2) ? 'Tell us your role' : null,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _name,
                maxLength: 50,
                inputFormatters: [
                  FilteringTextInputFormatter.deny(RegExp('[0-9]')),
                  FilteringTextInputFormatter.deny(RegExp(r'^\s')),
                  FilteringTextInputFormatter.deny(
                    RegExp(r'\s\s'),
                    replacementString: ' ',
                  ),
                ],
                textCapitalization: TextCapitalization.words,
                keyboardType: TextInputType.name,
                autofillHints: const [AutofillHints.name],
                autocorrect: false,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Your full name',
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                autocorrect: false,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                inputFormatters: const [PhoneInputFormatter()],
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _evidence,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'How can we verify this? (for the reviewer)',
                  hintText: 'Registration number, a booking confirmation, '
                      'the centre website where you are listed...',
                ),
                validator: (v) => (v == null || v.trim().length < 10)
                    ? 'Give the reviewer something to check'
                    : null,
              ),
              const SizedBox(height: 22),
              AppCta(
                label: _sending ? 'Sending...' : 'Send claim',
                enabled: !_sending,
                onTap: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
