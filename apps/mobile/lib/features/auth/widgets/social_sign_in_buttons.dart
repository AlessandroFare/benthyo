import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../auth_messages.dart';
import '../auth_providers.dart';

class SocialSignInButtons extends ConsumerStatefulWidget {
  const SocialSignInButtons({super.key});

  @override
  ConsumerState<SocialSignInButtons> createState() =>
      _SocialSignInButtonsState();
}

class _SocialSignInButtonsState extends ConsumerState<SocialSignInButtons> {
  String? _pending;
  String? _error;

  Future<void> _run(String provider, Future<void> Function() signIn) async {
    setState(() {
      _pending = provider;
      _error = null;
    });
    try {
      await signIn();
    } catch (e) {
      setState(() => _error = friendlyAuthMessage(e));
    } finally {
      if (mounted) setState(() => _pending = null);
    }
  }

  Widget _spinner(Color color) => SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2, color: color),
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final busy = _pending != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Text(
                'or',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        // Guideline 4.8: Apple sits next to Google at the same size.
        OutlinedButton.icon(
          onPressed: busy
              ? null
              : () => _run(
                    'apple',
                    ref.read(authRepositoryProvider).signInWithApple,
                  ),
          icon: _pending == 'apple'
              ? _spinner(scheme.onSurface)
              : const Icon(Icons.apple, size: 26),
          label: const Text('Continue with Apple'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(AppSpacing.minTapTarget),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          onPressed: busy
              ? null
              : () => _run(
                    'google',
                    ref.read(authRepositoryProvider).signInWithGoogle,
                  ),
          icon: _pending == 'google'
              ? _spinner(scheme.onSurface)
              : const Icon(Icons.g_mobiledata, size: 28),
          label: const Text('Continue with Google'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(AppSpacing.minTapTarget),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            _error!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.error,
                ),
            textAlign: TextAlign.center,
          ),
        ],
        if (kDebugMode) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Enable Apple and Google in your Supabase project '
            '(Authentication → Providers) and add this app URL to Redirect URLs.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontSize: 11,
                ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
