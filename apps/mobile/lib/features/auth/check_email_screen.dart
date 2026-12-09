import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui_kit.dart';
import 'auth_messages.dart';
import 'auth_providers.dart';

class CheckEmailScreen extends ConsumerStatefulWidget {
  const CheckEmailScreen({super.key, required this.email});

  final String email;

  @override
  ConsumerState<CheckEmailScreen> createState() => _CheckEmailScreenState();
}

class _CheckEmailScreenState extends ConsumerState<CheckEmailScreen> {
  bool _sending = false;
  String? _message;
  String? _error;

  Future<void> _resend() async {
    setState(() {
      _sending = true;
      _error = null;
      _message = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .resendSignupConfirmation(widget.email);
      setState(
        () => _message =
            'Confirmation email sent. Check your inbox and spam folder.',
      );
    } catch (e) {
      setState(() => _error = friendlyAuthMessage(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: insetOn(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: ruleOn(context)),
                  ),
                  child: Icon(
                    Icons.mark_email_unread_outlined,
                    size: 34,
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                ),
              ).enter(context),
              const SizedBox(height: 20),
              Text(
                'Check your email',
                style: TextStyle(
                  fontFamily: 'Barlow Condensed',
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  height: 1.05,
                  color: inkOn(context),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                'We sent a confirmation link to:',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14,
                  color: ink2On(context),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                widget.email,
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: inkOn(context),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              AppCard(
                color: insetOn(context),
                child: Text(
                  'Open the link in the email to activate your account. After '
                  'confirming, return here and sign in with the same password '
                  'you chose during registration.',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    fontSize: 13.5,
                    height: 1.5,
                    color: ink2On(context),
                  ),
                ),
              ),
              if (_message != null) ...[
                const SizedBox(height: 14),
                Kicker(_message!, color: okOn(context)),
              ],
              if (_error != null) ...[
                const SizedBox(height: 14),
                Kicker(_error!, color: errOn(context)),
              ],
              const Spacer(),
              AppCta(
                enabled: !_sending,
                onTap: _resend,
                label: _sending ? null : 'Resend confirmation email',
                child: _sending
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onSignal,
                        ),
                      )
                    : null,
              ),
              const SizedBox(height: 10),
              AppGhostButton(
                label: 'Back to sign in',
                onTap: () => context.go('/login'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
