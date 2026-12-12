import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'contour_painter.dart';
import 'photo_carousel.dart';

/// A scroll-aware hero image: stays anchored while the page scrolls
/// under it, then collapses to a regular app-bar-sized header. Use as
/// the first child of a [CustomScrollView] with [SliverAppBar] for the
/// full effect, or as a regular [Container] if the page uses a list.
class ParallaxHeroPhoto extends StatelessWidget {
  const ParallaxHeroPhoto({
    super.key,
    required this.imageUrl,
    required this.title,
    this.subtitle,
    this.tags = const [],
    this.height = 280,
    this.imageUrls,
  });

  final String? imageUrl;

  /// Every real photo the caller already loaded. 2+ switches the photo
  /// layer to [PhotoCarousel] (swipe/dots/arrows); 0–1 keeps the single
  /// image (or contour fallback) below exactly as before.
  final List<String>? imageUrls;
  final String title;
  final String? subtitle;
  final List<Widget> tags;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final carouselUrls = (imageUrls ?? [if (imageUrl != null) imageUrl!])
        .map((u) => u.trim())
        .where((u) => u.isNotEmpty)
        .toList(growable: false);

    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (carouselUrls.length > 1)
            PhotoCarousel(urls: carouselUrls)
          else if (carouselUrls.isNotEmpty)
            CachedNetworkImage(
              imageUrl: carouselUrls.first,
              fit: BoxFit.cover,
              placeholder: (_, __) => Container(
                color: scheme.surfaceContainerHighest,
                child: Center(
                  child: CircularProgressIndicator(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              errorWidget: (_, __, ___) => Container(
                color: scheme.surfaceContainerHighest,
                child: Icon(
                  Icons.image_not_supported_outlined,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                ),
              ),
            )
          else
            ColoredBox(
              color: scheme.onSurface,
              child: CustomPaint(
                // No photo: the brand's own drawn soundings instead of a
                // broken-image glyph.
                painter: ContourPainter(
                  grid: scheme.surface.withValues(alpha: 0.07),
                  contour: scheme.surface.withValues(alpha: 0.16),
                  mark: scheme.surface.withValues(alpha: 0.30),
                  variant: 2,
                ),
              ),
            ),
          // Two scrims: a light one at the top for the floating controls, and a
          // deep one at the bottom so a white title survives a bright sky.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66000000), Color(0x00000000)],
                stops: [0, 0.35],
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0xD9052F3A)],
                stops: [0.4, 1],
              ),
            ),
          ),
          Positioned(
            left: AppSpacing.md,
            right: AppSpacing.md,
            bottom: AppSpacing.lg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (tags.isNotEmpty) ...[
                  Wrap(spacing: AppSpacing.xs, runSpacing: AppSpacing.xs, children: tags),
                  const SizedBox(height: AppSpacing.sm),
                ],
                Text(
                  title,
                  style: textTheme.displayLarge?.copyWith(
                    color: Colors.white,
                    fontSize: 40,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.88),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
