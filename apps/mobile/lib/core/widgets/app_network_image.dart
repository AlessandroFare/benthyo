import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

/// Network image with a calm loading state: a flat placeholder while bytes
/// arrive, a 200 ms fade-in, and a quiet broken-image glyph on failure.
/// On mobile it uses the on-disk cache; on web it keeps `Image.network` so
/// the HTML <img> fallback still works on hosts without CORS headers.
/// Callers with a bespoke [errorBuilder] stay on `Image.network` everywhere:
/// its signature does not match `CachedNetworkImage.errorWidget`.
class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.webHtmlElementStrategy = WebHtmlElementStrategy.fallback,
    this.errorBuilder,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final int? cacheWidth;
  final WebHtmlElementStrategy webHtmlElementStrategy;
  final ImageErrorWidgetBuilder? errorBuilder;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final scheme = Theme.of(context).colorScheme;
    Widget defaultError(BuildContext context) => Container(
          width: width,
          height: height,
          color: scheme.surfaceContainerHighest,
          alignment: Alignment.center,
          child: Icon(
            Icons.broken_image_outlined,
            size: 20,
            color: scheme.onSurfaceVariant,
          ),
        );

    if (!kIsWeb && errorBuilder == null) {
      return CachedNetworkImage(
        imageUrl: url,
        width: width,
        height: height,
        fit: fit,
        memCacheWidth: cacheWidth,
        maxWidthDiskCache: cacheWidth,
        placeholder: (_, __) => Container(
          width: width,
          height: height,
          color: scheme.surfaceContainerHighest,
        ),
        errorWidget: (_, __, ___) => defaultError(context),
        fadeInDuration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
        fadeInCurve: Curves.easeOut,
      );
    }

    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      cacheWidth: cacheWidth,
      webHtmlElementStrategy: webHtmlElementStrategy,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          width: width,
          height: height,
          color: scheme.surfaceContainerHighest,
        );
      },
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          child: child,
        );
      },
      errorBuilder:
          errorBuilder ?? (context, error, stack) => defaultError(context),
    );
  }
}