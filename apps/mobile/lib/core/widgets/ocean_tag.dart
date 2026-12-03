import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Compact chart stamp. Square by default, with an optional tonal fill.
class OceanTag extends StatelessWidget {
  const OceanTag({
    super.key,
    required this.label,
    this.color,
    this.textColor,
  });

  final String label;
  final Color? color;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final resolvedColor = color ?? scheme.secondaryContainer;
    final resolvedTextColor = textColor ?? scheme.onSecondaryContainer;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: resolvedColor,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: resolvedTextColor,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class OceanTagRow extends StatelessWidget {
  const OceanTagRow({super.key, required this.tags});

  final List<OceanTag> tags;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: tags,
    );
  }
}
