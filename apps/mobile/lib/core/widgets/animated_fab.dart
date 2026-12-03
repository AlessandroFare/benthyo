import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Floating action button in the chart language: square, flat, signal
/// orange. A tap is the only motion — no idle pulse.
class AnimatedFab extends StatelessWidget {
  const AnimatedFab({
    super.key,
    required this.onPressed,
    required this.icon,
    this.tooltip,
    this.extended = false,
    this.label,
  });

  final VoidCallback onPressed;
  final Widget icon;
  final String? tooltip;
  final bool extended;
  final Widget? label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.sm),
    );

    final fab = extended
        ? FloatingActionButton.extended(
            heroTag: tooltip ?? 'fab',
            onPressed: onPressed,
            backgroundColor: scheme.tertiary,
            foregroundColor: scheme.onTertiary,
            elevation: 0,
            shape: shape,
            icon: icon,
            label: label ?? const SizedBox.shrink(),
          )
        : FloatingActionButton(
            heroTag: tooltip ?? 'fab',
            onPressed: onPressed,
            backgroundColor: scheme.tertiary,
            foregroundColor: scheme.onTertiary,
            elevation: 0,
            shape: shape,
            child: icon,
          );

    // The tooltip doubles as the accessible name.
    return Semantics(
      button: true,
      label: tooltip ?? 'Action',
      container: true,
      child: Tooltip(
        message: tooltip ?? '',
        child: fab,
      ),
    );
  }
}
