import 'package:material_ui/material_ui.dart';

/// Network image with a calm loading state: a flat placeholder while bytes
/// arrive, a 200 ms fade-in, and a quiet broken-image glyph on failure.
/// Built on `Image.network` so the web HTML <img> fallback still works on
/// hosts that send no CORS headers.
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
    final scheme = Theme.of(context).colorScheme;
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
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          child: child,
        );
      },
      errorBuilder:
          errorBuilder ??
          (context, error, stack) => Container(
            width: width,
            height: height,
            color: scheme.surfaceContainerHighest,
            alignment: Alignment.center,
            child: Icon(
              Icons.broken_image_outlined,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ),
    );
  }
}