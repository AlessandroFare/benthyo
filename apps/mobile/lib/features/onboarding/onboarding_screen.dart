import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/contour_painter.dart';
import 'onboarding_providers.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageController = PageController();
  int _currentPage = 0;

  static const _pages = [
    _OnboardingPageData(
      title: 'Explore dive sites',
      description:
          'Thousands of sites on one chart: depth, contours, conditions '
          'and the divers who know them.',
    ),
    _OnboardingPageData(
      title: 'Log every dive',
      description:
          'Depth, time, gas and temperature — offline on the boat, synced '
          'when you surface.',
    ),
    _OnboardingPageData(
      title: 'Report sightings',
      description:
          'Turn every observation into citizen science. Verified records '
          'feed GBIF and OBIS.',
    ),
    _OnboardingPageData(
      title: 'Keep your record',
      description:
          'A life list, badges and a profile that reads like a logbook, '
          'not a feed.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onNext() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    } else {
      _onGetStarted();
    }
  }

  void _onSkip() {
    _pageController.animateToPage(
      _pages.length - 1,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _onGetStarted() async {
    await ref.read(onboardingNotifierProvider.notifier).complete();
    if (!mounted) return;
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final padding = MediaQuery.of(context).padding;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            onPageChanged: (i) => setState(() => _currentPage = i),
            itemCount: _pages.length,
            itemBuilder: (context, index) => _OnboardingPage(
              data: _pages[index],
              index: index,
              count: _pages.length,
            ),
          ),
          Positioned(
            top: padding.top + 8,
            left: AppSpacing.md,
            right: AppSpacing.sm,
            child: Row(
              children: [
                Text(
                  'Benthyo',
                  style: textTheme.titleLarge?.copyWith(fontSize: 20),
                ),
                const SizedBox(width: 4),
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(top: 8),
                  color: scheme.tertiary,
                ),
                const Spacer(),
                if (_currentPage < _pages.length - 1)
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: scheme.onSurfaceVariant,
                    ),
                    onPressed: _onSkip,
                    child: const Text('Skip'),
                  ),
              ],
            ),
          ),
          Positioned(
            left: AppSpacing.md,
            right: AppSpacing.md,
            bottom: padding.bottom + 20,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PageIndicator(
                  count: _pages.length,
                  current: _currentPage,
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _onNext,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: Text(
                      _currentPage == _pages.length - 1
                          ? 'Get started'
                          : 'Next',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingPageData {
  const _OnboardingPageData({
    required this.title,
    required this.description,
  });

  final String title;
  final String description;
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.data,
    required this.index,
    required this.count,
  });

  final _OnboardingPageData data;
  final int index;
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final topPadding = MediaQuery.of(context).padding.top;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        topPadding + 56,
        AppSpacing.md,
        170,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 240,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: scheme.outline),
              ),
              child: CustomPaint(
                painter: ContourPainter(
                  grid: scheme.outline.withValues(alpha: 0.45),
                  contour: scheme.primary,
                  mark: scheme.onSurface,
                  variant: index,
                  label: '${18 + index * 7} m',
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'FIELD NOTE 0${index + 1} / 0$count',
            style: textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            data.title,
            style: textTheme.headlineLarge?.copyWith(
              fontSize: 34,
              height: 1.1,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            data.description,
            style: textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _PageIndicator extends StatelessWidget {
  const _PageIndicator({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: i == current ? 24 : 8,
          height: 2,
          color: i == current ? scheme.onSurface : scheme.outline,
        );
      }),
    );
  }
}
