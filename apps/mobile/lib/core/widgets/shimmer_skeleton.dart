import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A lightweight loading pulse with no external dependencies.
///
/// Wrap any placeholder shapes in [ShimmerSkeleton] to give them a soft
/// opacity pulse while data loads. No gradient sweep: the chart is flat.
class ShimmerSkeleton extends StatefulWidget {
  const ShimmerSkeleton({super.key, required this.child});

  final Widget child;

  @override
  State<ShimmerSkeleton> createState() => _ShimmerSkeletonState();
}

class _ShimmerSkeletonState extends State<ShimmerSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion: hold a steady placeholder rather than pulsing.
    if (MediaQuery.disableAnimationsOf(context)) {
      if (_controller.isAnimating) _controller.stop();
      _controller.value = 0.35;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: 0.55 + 0.45 * Curves.easeInOut.transform(_controller.value),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// A single skeleton block (square-cornered chart placeholder).
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 16,
    this.radius = AppRadius.sm,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: scheme.outline.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Ready-made skeleton for list screens: ruled rows with a leading stamp,
/// two text lines and a trailing marker.
class ListSkeleton extends StatelessWidget {
  const ListSkeleton({super.key, this.itemCount = 6, this.hasLeading = true});

  final int itemCount;
  final bool hasLeading;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ShimmerSkeleton(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          return Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm + 2,
            ),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: scheme.outline)),
            ),
            child: Row(
              children: [
                if (hasLeading) ...[
                  const SkeletonBox(
                    width: 40,
                    height: 40,
                    radius: AppRadius.sm,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 160, height: 16),
                      SizedBox(height: AppSpacing.sm),
                      SkeletonBox(width: 100, height: 12),
                    ],
                  ),
                ),
                const SkeletonBox(
                  width: 56,
                  height: 24,
                  radius: AppRadius.sm,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
