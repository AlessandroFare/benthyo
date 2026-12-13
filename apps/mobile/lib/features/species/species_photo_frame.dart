import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// A species photo shown whole, never cropped: the sharp copy sits contained
/// over a blurred copy of itself, so a panorama fills the frame instead of
/// losing the tail and a portrait keeps its head and fin.
class SpeciesPhotoFrame extends StatelessWidget {
  const SpeciesPhotoFrame({
    super.key,
    required this.imageUrl,
    this.fallback,
    this.blurBackdrop = true,
  });

  final String imageUrl;

  /// Shown when the photo cannot load (a drawn thumb, usually).
  final Widget? fallback;

  /// True fills the frame with a blurred copy of the photo; false uses the
  /// deep sea ink, which reads as a plate behind a tall portrait shot.
  final bool blurBackdrop;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final fade = reduce ? Duration.zero : const Duration(milliseconds: 200);

    return Stack(
      fit: StackFit.expand,
      children: [
        if (blurBackdrop) ...[
          ImageFiltered(
            imageFilter: ImageFilter.blur(
              sigmaX: 24,
              sigmaY: 24,
              tileMode: TileMode.clamp,
            ),
            child: CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              fadeInDuration: fade,
              placeholder: (_, __) => const ColoredBox(color: AppColors.abyss),
              errorWidget: (_, __, ___) =>
                  const ColoredBox(color: AppColors.abyss),
            ),
          ),
          ColoredBox(color: Colors.black.withValues(alpha: 0.22)),
        ] else
          const ColoredBox(color: AppColors.abyss),
        CachedNetworkImage(
          imageUrl: imageUrl,
          fit: BoxFit.contain,
          fadeInDuration: fade,
          placeholder: (_, __) => const SizedBox.shrink(),
          errorWidget: (_, __, ___) => fallback ?? const SizedBox.shrink(),
        ),
      ],
    );
  }
}
