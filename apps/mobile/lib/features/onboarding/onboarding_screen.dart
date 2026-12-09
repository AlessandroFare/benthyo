import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/mascot/benthyo_mascot.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/contour_painter.dart';
import '../../core/widgets/ui_kit.dart';
import '../dive_sites/dive_sites_providers.dart';
import 'onboarding_providers.dart';

/// The way in: the promise, two questions that change what comes next, and a
/// real first win. No account is asked for; the chart, the logbook form and the
/// species catalogue are all public, and sign-in waits until something has to
/// be saved.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();
  int _step = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int step) {
    setState(() => _step = step);
    _pages.animateToPage(
      step,
      duration: AppDurations.slow,
      curve: AppCurves.emphasized,
    );
  }

  Future<void> _finish(String location) async {
    await ref.read(onboardingNotifierProvider.notifier).complete();
    if (!mounted) return;
    context.go(location);
  }

  void _pickLevel(DiverLevel level) {
    ref.read(diverLevelProvider.notifier).state = level;
    // The answer is used again before the diver leaves the flow: the chart
    // opens on the sites they can actually dive.
    ref.read(diveSiteFiltersProvider.notifier).state = level.chartFilters;
    _go(2);
  }

  void _pickIntent(DiverIntent intent) {
    ref.read(diverIntentProvider.notifier).state = intent;
    _go(3);
  }

  String get _destination {
    switch (ref.watch(diverIntentProvider)) {
      case DiverIntent.log:
        return '/dive-logs/create';
      case DiverIntent.book:
        return '/login?next=%2Fslots';
      case DiverIntent.explore:
      case null:
        return '/map?locate=1';
    }
  }

  @override
  Widget build(BuildContext context) {
    final level = ref.watch(diverLevelProvider);
    final intent = ref.watch(diverIntentProvider) ?? DiverIntent.explore;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(
              step: _step,
              onBack: _step == 0 ? null : () => _go(_step - 1),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                // The flow is a few deliberate taps; a half-swipe would land
                // on a question whose answer was never given.
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _PromisePage(
                    onStart: () => _go(1),
                    onSignIn: () => _finish('/login'),
                  ),
                  _LevelPage(onPick: _pickLevel, onSkip: () => _go(2)),
                  _IntentPage(
                    onPick: _pickIntent,
                    onSkip: () {
                      ref.read(diverIntentProvider.notifier).state =
                          DiverIntent.explore;
                      _go(3);
                    },
                  ),
                  _ResultPage(
                    level: level,
                    intent: intent,
                    onPrimary: () => _finish(_destination),
                    onSecondary: () => _finish(
                      intent == DiverIntent.explore
                          ? '/login'
                          : '/map?locate=1',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Back arrow and a three-step bar. An onboarding with no visible end is the
/// reason people close it.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.step, required this.onBack});

  final int step;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      child: Row(
        children: [
          SizedBox(
            width: AppSpacing.minTapTarget,
            child: onBack == null
                ? null
                : IconButton(
                    tooltip: 'Back',
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back),
                  ),
          ),
          const SizedBox(width: AppSpacing.sm),
          if (step == 0)
            const Spacer()
          else
            Expanded(
              child: Row(
                children: [
                  for (var i = 1; i <= 3; i++) ...[
                    if (i > 1) const SizedBox(width: 6),
                    Expanded(
                      child: AnimatedContainer(
                        duration: AppDurations.base,
                        curve: AppCurves.standard,
                        height: 3,
                        decoration: BoxDecoration(
                          color: i <= step ? AppColors.deep : ruleOn(context),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Every step: content at the top, the one action at the bottom, and room to
/// scroll on a small phone instead of an overflow stripe.
class _PageBody extends StatelessWidget {
  const _PageBody({required this.top, required this.bottom});

  final Widget top;
  final Widget bottom;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - AppSpacing.lg * 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [top, bottom],
          ),
        ),
      ),
    );
  }
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: AppColors.deep,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
          ),
    );
  }
}

/// Nudi over the chart's own contour linework, never stock art.
class _NudiArt extends StatelessWidget {
  const _NudiArt({required this.mood});

  final MascotMood mood;

  static const _maxWidth = 320.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = math.min(_maxWidth, constraints.maxWidth);
        return SizedBox(
          height: w / BenthyoMascot.aspectRatio + AppSpacing.lg,
          width: double.infinity,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: ContourPainter(
                    contour: AppColors.contour.withValues(alpha: 0.32),
                    variant: 2,
                  ),
                ),
              ),
              BenthyoMascot(
                mood: mood,
                width: w,
                showShadow: true,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PromisePage extends StatelessWidget {
  const _PromisePage({required this.onStart, required this.onSignIn});

  final VoidCallback onStart;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return _PageBody(
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Eyebrow('Benthyo'),
          const SizedBox(height: AppSpacing.xs),
          const _NudiArt(mood: MascotMood.hello),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Find the dive site, book the boat, keep the logbook.',
            style: text.displayMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Dive sites with depth, contours and conditions — '
            'and the divers who know them.',
            style: text.bodyLarge?.copyWith(color: ink2On(context)),
          ),
        ],
      ),
      bottom: Column(
        children: [
          AppCta(label: 'Start', onTap: onStart),
          const SizedBox(height: 2),
          TextButton(
            onPressed: onSignIn,
            child: const Text('I already have an account'),
          ),
        ],
      ),
    );
  }
}

class _LevelPage extends StatelessWidget {
  const _LevelPage({required this.onPick, required this.onSkip});

  final ValueChanged<DiverLevel> onPick;
  final VoidCallback onSkip;

  static const _depth = {
    DiverLevel.justStarting: 'Beginner',
    DiverLevel.openWater: '0–18 m',
    DiverLevel.advanced: '18–30 m',
    DiverLevel.technical: 'All depths',
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return _PageBody(
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Eyebrow('1 of 2'),
          const SizedBox(height: AppSpacing.sm),
          Text('How far can you go?', style: text.displaySmall),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'It only sets which sites the chart opens on. You can change it '
            'any time.',
            style: text.bodyLarge?.copyWith(color: ink2On(context)),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (final level in DiverLevel.values)
            _OptionCard(
              title: level.label,
              blurb: level.blurb,
              trailing: _depth[level]!,
              onTap: () => onPick(level),
            ),
        ],
      ),
      bottom: TextButton(
        onPressed: onSkip,
        child: const Text('Skip for now'),
      ),
    );
  }
}

class _IntentPage extends StatelessWidget {
  const _IntentPage({required this.onPick, required this.onSkip});

  final ValueChanged<DiverIntent> onPick;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return _PageBody(
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Eyebrow('2 of 2'),
          const SizedBox(height: AppSpacing.sm),
          Text('What do you want first?', style: text.displaySmall),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'You can do all three later. This just decides where we start.',
            style: text.bodyLarge?.copyWith(color: ink2On(context)),
          ),
          const SizedBox(height: AppSpacing.lg),
          _OptionCard(
            icon: Icons.map_outlined,
            title: 'Find a dive site',
            blurb: 'The chart, centred on you',
            onTap: () => onPick(DiverIntent.explore),
          ),
          _OptionCard(
            icon: Icons.edit_note,
            title: 'Log a dive',
            blurb: 'Forty seconds, offline on the boat',
            onTap: () => onPick(DiverIntent.log),
          ),
          _OptionCard(
            icon: Icons.sailing,
            title: 'Book a boat',
            blurb: 'Departures from centres near you',
            onTap: () => onPick(DiverIntent.book),
          ),
        ],
      ),
      bottom: TextButton(
        onPressed: onSkip,
        child: const Text('Skip for now'),
      ),
    );
  }
}

class _ResultPage extends StatelessWidget {
  const _ResultPage({
    required this.level,
    required this.intent,
    required this.onPrimary,
    required this.onSecondary,
  });

  final DiverLevel? level;
  final DiverIntent intent;
  final VoidCallback onPrimary;
  final VoidCallback onSecondary;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    final (headline, body, cta, footnote, mood) = switch (intent) {
      DiverIntent.log => (
          'Log your first dive.',
          'Depth, time, gas and temperature — offline on the boat, synced '
              'when you surface. Save it to an account whenever you like.',
          'Log a dive',
          'Works without an account.',
          MascotMood.hello,
        ),
      DiverIntent.book => (
          'Boats are one tap away.',
          'Departures, prices and the waiver in one place. Booking needs an '
              'account — it is the only part of Benthyo that does.',
          'Sign in to see boats',
          'Looking around stays free.',
          MascotMood.think,
        ),
      DiverIntent.explore => (
          'Your chart is ready.',
          level == null
              ? 'Every site on one chart, centred on you. Free, no account, '
                  'nothing to set up.'
              : 'Every site at your level, centred on you. Free, no account, '
                  'nothing to set up.',
          'Open the chart',
          'No account needed.',
          MascotMood.celebrate,
        ),
    };

    final summary = [
      if (level != null) level!.label,
      intent.label,
    ].join('  ·  ');

    return _PageBody(
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _NudiArt(mood: mood),
          const SizedBox(height: AppSpacing.sm),
          Text(headline, style: text.displaySmall),
          const SizedBox(height: AppSpacing.sm),
          Text(
            body,
            style: text.bodyLarge?.copyWith(color: ink2On(context)),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            summary,
            style: text.labelSmall?.copyWith(
              color: AppColors.deep,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
      bottom: Column(
        children: [
          AppCta(label: cta, onTap: onPrimary),
          const SizedBox(height: AppSpacing.xs),
          Text(
            footnote,
            style: text.bodySmall?.copyWith(color: ink2On(context)),
          ),
          Text(
            'Sound effects are on. Turn them off any time in Settings ? Sounds.',
            style: text.bodySmall?.copyWith(color: ink2On(context)),
          ),
          TextButton(
            onPressed: onSecondary,
            child: Text(
              intent == DiverIntent.explore
                  ? 'I already have an account'
                  : 'Just open the chart',
            ),
          ),
        ],
      ),
    );
  }
}

/// One answer. Press, haptic and scale come from [OceanCard], the same way a
/// dive site or a departure is tapped everywhere else.
class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.title,
    required this.blurb,
    required this.onTap,
    this.icon,
    this.trailing,
  });

  final String title;
  final String blurb;
  final VoidCallback onTap;
  final IconData? icon;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            if (icon != null) ...[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.water,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, size: 21, color: AppColors.deep),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: inkOn(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    blurb,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 12.5,
                      color: ink2On(context),
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              Kicker(trailing!, color: ink3On(context)),
            ],
            const SizedBox(width: 6),
            Icon(Icons.chevron_right, size: 18, color: ink3On(context)),
          ],
        ),
      ),
    );
  }
}
