import 'package:material_ui/material_ui.dart';

/// Translucent pill for a dark hero header (Import/Export, Bookings):
/// white 16% stadium with a light stroke. Visual pill stays compact but
/// the hit area is at least 48 px (03 §3). With [iconOnly] the pill becomes
/// a 48dp round target and the label lives on the tooltip/semantics, so
/// hero corners stay quiet.
class GlassHeroChip extends StatelessWidget {
  const GlassHeroChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconOnly = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool iconOnly;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      onTap: onTap,
      child: Tooltip(
        message: label,
        child: Material(
          color: Colors.white.withValues(alpha: 0.16),
          shape: StadiumBorder(
            side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: 48,
                minWidth: iconOnly ? 48 : 0,
              ),
              child: Center(
                child: iconOnly
                    ? Icon(icon, size: 19, color: Colors.white)
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, size: 15, color: Colors.white),
                            const SizedBox(width: 6),
                            Text(
                              label,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
