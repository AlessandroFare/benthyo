import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// A single skeleton block (square-cornered chart placeholder). Wrap the
/// shapes that compose a loading state in `AppSkeleton` (ui_kit) to bone
/// them; this file only owns the box shape, not the animation system.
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
