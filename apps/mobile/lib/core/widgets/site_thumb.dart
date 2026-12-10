import 'package:material_ui/material_ui.dart';

import '../models/enums.dart';
import '../theme/app_theme.dart';
import 'app_network_image.dart';

/// A dive site's thumb: its catalogue photograph when one exists, else the
/// drawn stand-in art whose colour and mark say what kind of site it is
/// (wreck, cave, reef...), so a list is not a wall of the same generic icon.
class SiteThumb extends StatelessWidget {
  const SiteThumb({
    super.key,
    required this.siteType,
    this.imageUrl,
    this.width = 42,
    this.height = 42,
    this.radius = 13,
  });

  final SiteType? siteType;

  /// Catalogue photo (`DiveSite.heroImageUrl`). Layered over the art, so a
  /// broken URL degrades to the drawing, never to a broken-image glyph.
  final String? imageUrl;
  final double width;
  final double height;
  final double radius;

  static const _art = {
    SiteType.reef: ([Color(0xFF0E7C86), Color(0xFF0B3F52)], Icons.grain),
    SiteType.wall: ([Color(0xFF0B3F52), Color(0xFF08262E)], Icons.landscape),
    SiteType.wreck: ([Color(0xFF6B3A2A), Color(0xFF2E1A14)], Icons.sailing),
    SiteType.cave: ([Color(0xFF241B3A), Color(0xFF14243A)], Icons.dark_mode),
    SiteType.pinnacle: (
      [Color(0xFF175A7A), Color(0xFF0B2A3A)],
      Icons.change_history
    ),
    SiteType.muck: ([Color(0xFF2E3A24), Color(0xFF142E1E)], Icons.grass),
    SiteType.other: (
      [Color(0xFF0E7C86), Color(0xFF08262E)],
      Icons.scuba_diving
    ),
  };

  @override
  Widget build(BuildContext context) {
    final (colors, icon) = _art[siteType] ?? _art[SiteType.other]!;
    final art = Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(icon, size: width * 0.46, color: AppColors.mint),
    );
    final url = imageUrl;
    if (url == null) return art;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AppNetworkImage(
        url,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => art,
      ),
    );
  }
}
