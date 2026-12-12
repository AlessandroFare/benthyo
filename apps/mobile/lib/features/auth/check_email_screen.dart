import 'dart:async';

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

  // Submit spinner discipline (same rule as AsyncValueWidget): the trigger
  // answers at once (disabled), the spinner shows only after 300 ms and,
  // once shown, stays at least 500 ms.
  bool _showSpinner = false;
  Timer? _spinnerTimer;
  DateTime? _spinnerShownAt;

  void _beginSpinner() {
    _spinnerTimer?.cancel();
    _spinnerTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      _spinnerShownAt = DateTime.now();
      setState(() => _showSpinner = true);
    });
  }

  Future<void> _holdSpinnerMin() async {
    final shownAt = _spinnerShownAt;
    if (shownAt == null) return;
    final remaining = const Duration(milliseconds: 500) -
        DateTime.now().difference(shownAt);
    if (remaining > Duration.zero) await Future<void>.delayed(remaining);
  }

  void _endSpinner() {
    _spinnerTimer?.cancel();
    _spinnerTimer = null;
    _spinnerShownAt = null;
    if (mounted) {
      setState(() {
        _sending = false;
        _showSpinner = false;
      });
    }
  }

  @override
  void dispose() {
    _spinnerTimer?.cancel();
    super.dispose();
  }

  Future<void> _resend() async {
    setState(() {
      _sending = true;
      _error = null;
      _message = null;
    });
    _beginSpinner();
    try {
      await ref
          .read(authRepositoryProvider)
          .resendSignupConfirmation(widget.email);
      if (!mounted) return;
      await _holdSpinnerMin();
      if (!mounted) return;
      setState(
        () => _message =
            'Confirmation email sent. Check your inbox and spam folder.',
      );
    } catch (e) {
      if (!mounted) return;
      await _holdSpinnerMin();
      if (!mounted) return;
      setState(() => _error = friendlyAuthMessage(e));
    } finally {
      _endSpinner();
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
                  fontSize: 14,
                  color: ink2On(context),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                widget.email,
                style: TextStyle(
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
                label: _showSpinner ? null : 'Resend confirmation email',
                child: _showSpinner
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
