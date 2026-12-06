import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Tinted squircle behind a row or tile icon: the small coloured tile that
/// stops a list of bare icons reading as raw settings. One calm tint for
/// every surface — the chip carries the "water" wash, the icon stays deep.
class IconChip extends StatelessWidget {
  const IconChip({super.key, required this.child, this.size = 36});

  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: insetOn(context),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Center(child: child),
    );
  }
}
