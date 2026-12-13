import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../sound/app_sound.dart';
import '../theme/app_theme.dart';

/// Pressable card with a subtle scale-down micro-interaction on tap,
/// soft elevation and consistent radius. The building block for list
/// items across the app.
class OceanCard extends StatefulWidget {
  const OceanCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.margin = EdgeInsets.zero,
    this.gradient,
    this.borderColor,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Gradient? gradient;
  final Color? borderColor;

  @override
  State<OceanCard> createState() => _OceanCardState();
}

class _OceanCardState extends State<OceanCard> {
  bool _pressed = false;
  // Only set while a keyboard is driving; a finger never sees a focus ring.
  bool _focused = false;

  void _setPressed(bool value) {
    if (widget.onTap == null && widget.onLongPress == null) return;
    setState(() => _pressed = value);
  }

  void _activate() {
    if (widget.onTap == null) return;
    widget.onTap!.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final card = AnimatedScale(
      // Reduce motion: the card stays put and dims instead, so the press still
      // answers. Down is quick and lands; back up keeps a little spring.
      scale: _pressed && !reduce ? 0.98 : 1.0,
      duration: _pressed ? AppDurations.fast : AppDurations.base,
      curve: _pressed ? AppCurves.standard : AppCurves.spring,
      child: AnimatedOpacity(
        opacity: _pressed && reduce ? 0.72 : 1,
        duration: AppDurations.fast,
        child: AnimatedContainer(
          duration: AppDurations.fast,
          margin: widget.margin,
          decoration: BoxDecoration(
            color: widget.gradient == null
                ? theme.colorScheme.surfaceContainerHighest
                : null,
            gradient: widget.gradient,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: widget.borderColor ?? theme.colorScheme.outline,
            ),
          ),
          // Drawn over the edge, so keyboard focus costs no layout shift.
          foregroundDecoration: _focused
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border:
                      Border.all(color: theme.colorScheme.primary, width: 2),
                )
              : null,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: Padding(padding: widget.padding, child: widget.child),
          ),
        ),
      ),
    );

    if (widget.onTap == null && widget.onLongPress == null) return card;

    return FocusableActionDetector(
      onShowFocusHighlight: (value) => setState(() => _focused = value),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _setPressed(false);
            // Keyboard activation is not a pointer tap, so the root tap region
            // never sees it and would stay silent; play it here. A finger tap
            // is played once by the region, which now matches a GestureDetector
            // too — playing it here as well would double it.
            AppSound.play(SoundMoment.tap);
            _activate();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: _activate,
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                widget.onLongPress!.call();
              },
        child: card,
      ),
    );
  }
}

/// Compact pill badge used inside cards (depth, gas mix, counts...).
class OceanBadge extends StatelessWidget {
  const OceanBadge({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.filled = false,
  });

  final String label;
  final IconData? icon;
  final Color? color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: filled ? c : c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: filled ? Colors.white : c),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: filled ? Colors.white : c,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
