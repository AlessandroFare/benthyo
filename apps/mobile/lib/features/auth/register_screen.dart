import 'dart:async';

import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/mascot/benthyo_mascot.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bottom_padding.dart';
import '../../core/widgets/wave_header.dart';
import '../../core/widgets/ui_kit.dart';
import 'auth_messages.dart';
import 'auth_providers.dart';
import 'widgets/legal_notice.dart';
import 'widgets/social_sign_in_buttons.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _usernameController = TextEditingController();
  final _nameController = TextEditingController();
  final _usernameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  bool _loading = false;

  // Submit spinner discipline (same rule as AsyncValueWidget): the trigger
  // answers at once (disabled), the spinner shows only after 300 ms and,
  // once shown, stays at least 500 ms.
  bool _showSpinner = false;
  Timer? _spinnerTimer;
  DateTime? _spinnerShownAt;
  bool _obscurePassword = true;
  String? _error;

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
    // The strength meter and the readiness line read the controllers on
    // every keystroke.
    _passwordController.addListener(_refresh);
    _emailController.addListener(_refresh);
    _usernameController.addListener(_refresh);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!animationsEnabled(context)) _entryController.value = 1;
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  String? _usernameValidator(String? v) {
    if (v == null || v.length < 3) {
      return 'Min 3 characters';
    }
    if (!RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(v)) {
      return 'Letters, numbers, . _ - only';
    }
    return null;
  }

  String? _emailValidator(String? v) =>
      v != null && v.contains('@') ? null : 'Enter a valid email';

  String? _passwordValidator(String? v) =>
      v != null && v.length >= 6 ? null : 'Min 6 characters';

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
        _loading = false;
        _showSpinner = false;
      });
    }
  }

  @override
  void dispose() {
    _spinnerTimer?.cancel();
    _passwordController.removeListener(_refresh);
    _emailController.removeListener(_refresh);
    _usernameController.removeListener(_refresh);
    _emailController.dispose();
    _passwordController.dispose();
    _usernameController.dispose();
    _nameController.dispose();
    _usernameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _entryController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      // Focus the first field in error; its message is already attached by
      // the validator. No shake here: the keyed flutter_animate wrapper
      // recreates the form subtree and would wipe the per-field errors it
      // just showed (verified in tests). Shake stays for server errors.
      final firstError = _usernameValidator(_usernameController.text) != null
          ? _usernameFocus
          : _emailValidator(_emailController.text) != null
              ? _emailFocus
              : _passwordFocus;
      firstError.requestFocus();
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    _beginSpinner();
    try {
      final email = _emailController.text.trim();
      final result = await ref.read(authRepositoryProvider).signUp(
            email: email,
            password: _passwordController.text,
            username: _usernameController.text.trim(),
            fullName: _nameController.text.trim(),
          );

      if (!mounted) return;
      await _holdSpinnerMin();
      if (!mounted) return;

      if (result.needsEmailConfirmation) {
        context.go('/check-email?email=${Uri.encodeComponent(email)}');
        return;
      }

      context.go('/profile-setup');
    } catch (e) {
      if (!mounted) return;
      await _holdSpinnerMin();
      if (!mounted) return;
      setState(() {
        _error = friendlyAuthMessage(e);
        _shakeCount++;
      });
    } finally {
      _endSpinner();
    }
  }

  /// Shakes [child] each time [count] changes (a failed attempt). Keyed so
  /// flutter_animate replays the effect; skipped with reduced motion.
  Widget _shaken(BuildContext context, int count, Widget child) {
    if (count == 0 || !animationsEnabled(context)) return child;
    return child
        .animate(key: ValueKey(count))
        .shake(hz: 4, duration: 380.ms, curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final topInset = MediaQuery.paddingOf(context).top;
    final usernameReady =
        _usernameValidator(_usernameController.text) == null;
    final emailReady = _emailValidator(_emailController.text) == null;
    final passwordReady =
        _passwordValidator(_passwordController.text) == null;
    final formReady = usernameReady && emailReady && passwordReady;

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
                  waveHeight: 34,
                  image: const AssetImage('assets/heroes/register-cuttle.jpg'),
                  imageCredit: 'Christian Gloor · CC BY 2.0',
                  padding: EdgeInsets.fromLTRB(
                    20,
                    topInset + 8,
                    20,
                    34 + AppSpacing.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          AppIconButton.back(context,
                              dark: true,
                              onTap: () => context.go('/login'),
                            ),
                          const Spacer(),
                          Hero(
                            tag: 'benthyo-logo',
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: Image.asset(
                                'assets/brand/icon-1024.png',
                                width: 26,
                                height: 26,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'NEW DIVER',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.mint,
                              letterSpacing: 1.4,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Join Benthyo',
                                  style: textTheme.displayLarge?.copyWith(
                                    color: Colors.white,
                                    fontSize: 34,
                                    height: 1,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Create your diver profile and start '
                                  'logging.',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const BenthyoMascot(
                            width: 76,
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
                      AppCard(
                        color: insetOn(context),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.mark_email_unread_outlined,
                              size: 18,
                              color: AppColors.deep,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Check your email after registering to '
                                'confirm your account.',
                                style: textTheme.bodySmall?.copyWith(
                                  color: ink2On(context),
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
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
                                  controller: _usernameController,
                                  focusNode: _usernameFocus,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Username',
                                    prefixIcon:
                                        Icon(Icons.alternate_email_outlined),
                                    hintText: 'e.g. deepdiver42',
                                  ),
                                  validator: _usernameValidator,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                TextFormField(
                                  controller: _nameController,
                                  maxLength: 50,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.deny(
                                      RegExp('[0-9]'),
                                    ),
                                    FilteringTextInputFormatter.deny(
                                      RegExp(r'^\s'),
                                    ),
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
                                    labelText: 'Full name',
                                    prefixIcon: Icon(Icons.person_outline),
                                    counterText: '',
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                TextFormField(
                                  controller: _emailController,
                                  focusNode: _emailFocus,
                                  keyboardType: TextInputType.emailAddress,
                                  autocorrect: false,
                                  autofillHints: const [AutofillHints.email],
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    prefixIcon: Icon(Icons.email_outlined),
                                  ),
                                  validator: _emailValidator,
                                ),
                                const SizedBox(height: AppSpacing.md),
                                TextFormField(
                                  controller: _passwordController,
                                  focusNode: _passwordFocus,
                                  obscureText: _obscurePassword,
                                  autofillHints: const [
                                    AutofillHints.newPassword,
                                  ],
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
                                  validator: _passwordValidator,
                                ),
                                if (_passwordController.text.isNotEmpty) ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  _PasswordStrength(
                                    password: _passwordController.text,
                                  ),
                                ],
                                if (_error != null) ...[
                                  const SizedBox(height: AppSpacing.md),
                                  AppCard(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .error
                                        .withValues(alpha: 0.08),
                                    border: Border.all(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error
                                          .withValues(alpha: 0.35),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.error_outline,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .error,
                                          size: 18,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _error!,
                                            style:
                                                textTheme.bodySmall?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .error,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: AppSpacing.md),
                                // S2: depth line = form readiness, always
                                // paired with its state word. Recomputed from
                                // the existing validators on every keystroke;
                                // no animation while typing. Full name is
                                // optional (no validator) and does not count.
                                Row(
                                  children: [
                                    Expanded(
                                      child: Container(
                                        height: 3,
                                        decoration: BoxDecoration(
                                          color: ruleOn(context),
                                          borderRadius:
                                              BorderRadius.circular(2),
                                        ),
                                        child: FractionallySizedBox(
                                          alignment: Alignment.centerLeft,
                                          widthFactor: (usernameReady
                                                  ? 1 / 3
                                                  : 0) +
                                              (emailReady ? 1 / 3 : 0) +
                                              (passwordReady ? 1 / 3 : 0),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: AppColors.deep,
                                              borderRadius:
                                                  BorderRadius.circular(2),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Text(
                                      formReady ? 'Ready' : 'Not ready yet',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: ink2On(context),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.lg),
                                AppCta(
                                  enabled: !_loading,
                                  onTap: _submit,
                                  label:
                                      _showSpinner ? null : 'Create account',
                                  child: _showSpinner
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
                                const SizedBox(height: AppSpacing.md),
                                const SocialSignInButtons(),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const LegalNotice(),
                      const SizedBox(height: AppSpacing.sm),
                      TextButton(
                        onPressed: () => context.go('/login'),
                        child: const Text('Already have an account? Sign in'),
                      ),
                      const SizedBox(height: AppSpacing.xl),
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

/// Password strength: length, mixed case, a digit and a symbol, as a
/// four-step gauge that fills as the diver types. Guidance only — the
/// server stays the judge.
class _PasswordStrength extends StatelessWidget {
  const _PasswordStrength({required this.password});

  final String password;

  int get _score {
    var score = 0;
    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    final hasLower = password.contains(RegExp(r'[a-z]'));
    final hasUpper = password.contains(RegExp(r'[A-Z]'));
    if (hasLower && hasUpper) score++;
    if (password.contains(RegExp(r'[0-9]')) &&
        password.contains(RegExp(r'[^A-Za-z0-9]'))) {
      score++;
    }
    return score;
  }

  @override
  Widget build(BuildContext context) {
    final score = _score;
    const labels = ['Weak', 'Fair', 'Good', 'Strong'];
    final color = switch (score) {
      0 => Theme.of(context).colorScheme.error,
      1 => AppColors.amber,
      2 => AppColors.deep,
      _ => AppColors.ok,
    };
    return Row(
      children: [
        Expanded(
          child: LinearPercentIndicator(
            percent: (score + 1) / 4,
            animation: true,
            animationDuration:
                MediaQuery.disableAnimationsOf(context) ? 0 : 350,
            lineHeight: 6,
            barRadius: const Radius.circular(3),
            backgroundColor: insetOn(context),
            progressColor: color,
            padding: EdgeInsets.zero,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          labels[score],
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}
