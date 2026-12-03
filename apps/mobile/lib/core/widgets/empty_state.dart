import 'package:material_ui/material_ui.dart';

import '../mascot/benthyo_mascot.dart';
import '../theme/app_theme.dart';

/// Ruled plate empty state with a short fade + scale entrance.
///
/// The icon sits in a square chart plate so empty screens still feel
/// designed rather than broken. Screens that want a warmer hand-off pass a
/// [mascot] mood instead: Nudi takes the plate's place and does the talking.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.icon,
    this.mascot,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  }) : assert(icon != null || mascot != null);

  final IconData? icon;

  /// Nudi's mood when he appears here. Null keeps the chart plate.
  final MascotMood? mascot;

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: reduce ? Duration.zero : AppDurations.slow,
        curve: AppCurves.emphasized,
        builder: (context, value, child) {
          return Opacity(
            opacity: value,
            child: Transform.scale(
              scale: 0.92 + value * 0.08,
              child: child,
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (mascot != null)
                BenthyoMascot(mood: mascot!, width: 136, showShadow: true)
              else
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: theme.colorScheme.outline),
                  ),
                  child: Icon(
                    icon,
                    size: 30,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: AppSpacing.sm),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: Text(
                    subtitle!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface
                          .withValues(alpha: 0.6),
                      height: 1.5,
                    ),
                  ),
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}