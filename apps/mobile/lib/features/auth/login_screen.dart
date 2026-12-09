import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/mascot/benthyo_mascot.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/ui_kit.dart';
import '../../core/widgets/wave_header.dart';
import 'auth_messages.dart';
import 'auth_providers.dart';
import 'widgets/legal_notice.dart';
import 'widgets/social_sign_in_buttons.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.next});

  /// Where to land after sign-in when a signed-out visitor was sent here from
  /// an account-only screen. Null for a normal sign-in.
  final String? next;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;
  bool _showResendHint = false;

  /// Bumped on every failed attempt so the form shakes again.
  int _shakeCount = 0;

  late final AnimationController _entryController;
  late final Animation<double> _fadeIn;
  late final Animation<Offset> _slideIn;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
    _fadeIn = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOut,
    );
    _slideIn = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _entryController, curve: AppCurves.emphasized),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _entryController.dispose();
    super.dispose();
  }

  Future<void> _resendConfirmation() async {
    final email = _emailController.text.trim();
    if (!email.contains('@')) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).resendSignupConfirmation(email);
      if (!mounted) return;
      context.go('/check-email?email=${Uri.encodeComponent(email)}');
    } catch (e) {
      setState(() => _error = friendlyAuthMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
      _showResendHint = false;
    });
    try {
      await ref.read(authRepositoryProvider).signIn(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      TextInput.finishAutofillContext();
      if (!mounted) return;
      context.go(_target);
    } catch (e) {
      setState(() {
        _error = friendlyAuthMessage(e);
        _showResendHint =
            isEmailNotConfirmedError(e) || isInvalidCredentialsError(e);
        _shakeCount++;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Shakes [child] each time [count] changes (a failed sign-in). Keyed so
  /// flutter_animate replays the effect; skipped with reduced motion.
  Widget _shaken(BuildContext context, int count, Widget child) {
    if (count == 0 || !animationsEnabled(context)) return child;
    return child
        .animate(key: ValueKey(count))
        .shake(hz: 4, duration: 380.ms, curve: Curves.easeOutCubic);
  }

  /// Where to go after a successful sign-in: back to the screen that sent the
  /// visitor here, or the chart for a normal sign-in.
  String get _target {
    final next = widget.next;
    if (next != null && next.startsWith('/') && !next.startsWith('//')) {
      return next;
    }
    return '/map';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: FadeTransition(
        opacity: _fadeIn,
        child: SlideTransition(
          position: _slideIn,
          child: SingleChildScrollView(
            padding: EdgeInsets.zero,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WaveHeader(
                  deep: true,
                  waveHeight: 40,
                  padding: EdgeInsets.fromLTRB(
                    20,
                    topInset + 16,
                    20,
                    40 + AppSpacing.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const BenthyoLockup(
                        iconSize: 42,
                        heroTag: 'benthyo-logo',
                      ),
                      const SizedBox(height: 26),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Welcome back',
                                  style: textTheme.displayLarge?.copyWith(
                                    color: Colors.white,
                                    fontSize: 34,
                                    height: 1,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Log dives, track species, explore sites.',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.78),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const BenthyoMascot(
                            width: 88,
                            showShadow: true,
                          ).bob(context),
                        ],
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 0).copyWith(
                    bottom: BottomPadding.of(context, minimum: AppSpacing.xl),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'SIGN IN',
                        style: textTheme.labelSmall?.copyWith(
                          color: ink3On(context),
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AutofillGroup(
                        onDisposeAction: AutofillContextAction.cancel,
                        child: Form(
                          key: _formKey,
                          child: _shaken(
                            context,
                            _shakeCount,
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextFormField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  autocorrect: false,
                                  autofillHints: const [AutofillHints.email],
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    prefixIcon: Icon(Icons.email_outlined),
                                  ),
                                  validator: (v) => v != null && v.contains('@')
                                      ? null
                                      : 'Enter a valid email',
                                ),
                                const SizedBox(height: AppSpacing.md),
                                TextFormField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  autofillHints: const [AutofillHints.password],
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _submit(),
                                  decoration: InputDecoration(
                                    labelText: 'Password',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      tooltip: _obscurePassword
                                          ? 'Show password'
                                          : 'Hide password',
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                    ),
                                  ),
                                  validator: (v) => v != null && v.length >= 6
                                      ? null
                                      : 'Min 6 characters',
                                ),
                                if (_error != null) ...[
                                  const SizedBox(height: AppSpacing.md),
                                  AnimatedSize(
                                    duration: AppDurations.base,
                                    child: Container(
                                      padding: const EdgeInsets.all(
                                        AppSpacing.sm + 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: scheme.error
                                            .withValues(alpha: 0.08),
                                        borderRadius:
                                            BorderRadius.circular(AppRadius.sm),
                                        border: Border.all(
                                          color: scheme.error
                                              .withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.error_outline,
                                            color: scheme.error,
                                            size: 16,
                                          ),
                                          const SizedBox(width: AppSpacing.xs),
                                          Expanded(
                                            child: Text(
                                              _error!,
                                              style:
                                                  textTheme.bodySmall?.copyWith(
                                                color: scheme.error,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                                if (_showResendHint) ...[
                                  const SizedBox(height: AppSpacing.xs),
                                  TextButton(
                                    onPressed:
                                        _loading ? null : _resendConfirmation,
                                    child: const Text(
                                      'Resend confirmation email',
                                    ),
                                  ),
                                ],
                                const SizedBox(height: AppSpacing.lg),
                                AppCta(
                                  enabled: !_loading,
                                  onTap: _submit,
                                  label: _loading ? null : 'Sign in',
                                  child: _loading
                                      ? const SizedBox(
                                          height: 22,
                                          width: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: AppColors.onSignal,
                                          ),
                                        )
                                      : null,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const SocialSignInButtons(),
                      const SizedBox(height: AppSpacing.lg),
                      AppGhostButton(
                        label: 'Create an account',
                        onTap: () => context.go('/register'),
                      ),
                      TextButton(
                        onPressed: () => context.go('/map'),
                        child: const Text(
                          'Browse the chart without an account',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const LegalFooter(),
                      const SizedBox(height: AppSpacing.xl),
                      Container(height: 1, color: scheme.outline),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'BENTHYO · HYDROGRAPHIC DIVING LOG',
                        textAlign: TextAlign.center,
                        style: textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
