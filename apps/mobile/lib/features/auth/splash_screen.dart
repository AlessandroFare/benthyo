import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/user_profile.dart';
import '../../core/supabase/supabase_client.dart';
import '../../core/theme/app_theme.dart';
import 'auth_providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key, this.next});

  /// Where a shared link was heading before the auth check interrupted it.
  final String? next;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  @visibleForTesting
  static Duration navigationDelay = const Duration(milliseconds: 1800);

  late final AnimationController _logoController;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<double> _titleFade;
  late final Animation<Offset> _titleSlide;

  @override
  void initState() {
    super.initState();

    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _logoScale = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: AppCurves.spring),
    );
    _logoFade = CurvedAnimation(
      parent: _logoController,
      curve: Curves.easeOut,
    );
    _titleFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: const Interval(0.5, 1.0, curve: Curves.easeOut),
      ),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: const Interval(0.5, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _logoController.forward();
    Future.delayed(navigationDelay, _navigate);
  }

  @override
  void dispose() {
    _logoController.dispose();
    super.dispose();
  }

  Future<void> _navigate() async {
    if (!mounted) return;
    final authenticated = ref.read(isAuthenticatedProvider);
    if (!authenticated) {
      final next = widget.next;
      // A visitor who has finished onboarding belongs on the chart, not in a
      // login form. The chart is public and is where the onboarding sent them.
      context.go(
        next == null ? '/map' : '/login?next=${Uri.encodeComponent(next)}',
      );
      return;
    }
    UserProfile? profile;
    try {
      profile = await ref.read(userProfileProvider.future);
    } catch (_) {
      // Offline: do not trap the diver on the splash screen. The map and
      // cached data still work; profile setup can wait for the next launch.
      if (!mounted) return;
      context.go(widget.next ?? '/map');
      return;
    }
    if (!mounted) return;
    if (profile?.isProfileComplete ?? false) {
      context.go(widget.next ?? '/map');
    } else {
      context.go('/profile-setup');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ScaleTransition(
                scale: _logoScale,
                child: FadeTransition(
                  opacity: _logoFade,
                  child: Container(
                    width: 88,
                    height: 88,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: scheme.onSurface,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      'B',
                      style: textTheme.displayLarge?.copyWith(
                        color: scheme.surface,
                        fontSize: 50,
                        height: 1,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              FadeTransition(
                opacity: _titleFade,
                child: SlideTransition(
                  position: _titleSlide,
                  child: Column(
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Benthyo',
                            style: textTheme.displayMedium?.copyWith(
                              fontSize: 40,
                              height: 1,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            width: 7,
                            height: 7,
                            margin: const EdgeInsets.only(bottom: 7),
                            color: scheme.tertiary,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'HYDROGRAPHIC DIVING LOG',
                        style: textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl + AppSpacing.xl),
              FadeTransition(
                opacity: _titleFade,
                child: SizedBox(
                  width: 120,
                  child: LinearProgressIndicator(
                    minHeight: 2,
                    backgroundColor: scheme.outline,
                    valueColor: AlwaysStoppedAnimation<Color>(scheme.onSurface),
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
