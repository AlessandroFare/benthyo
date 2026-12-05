# Fix: Photos pop in with no loading state

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/smooth-image-loading
- **Needs new dependency**: none (`cached_network_image` is already in `pubspec.yaml`)

## Why

Remote photos arrive with no placeholder, so a grey hole or a layout shift sits where the picture will be and then the image snaps in. A flat placeholder while bytes arrive, a short fade, and one quiet broken-image glyph make the page feel calm and stop the jump.

## Where

Ten `Image.network` calls have no placeholder. Several already carry a bespoke `errorBuilder`; keep each one.

- `lib/core/widgets/photo_viewer.dart:41` — `Image.network(widget.urls[i], fit: BoxFit.contain, webHtmlElementStrategy: WebHtmlElementStrategy.fallback)`
- `lib/features/bookings/trip_album_screen.dart:156` — `Image.network(photo.url, cacheWidth: 600, fit: BoxFit.cover, ... errorBuilder: ...)`
- `lib/features/challenges/challenges_screen.dart:431` — `Image.network(url!, cacheWidth: 160, width: size, height: size, fit: BoxFit.cover, errorBuilder: ...)`
- `lib/features/dive_logs/dive_log_detail_screen.dart:61` — `Image.network(url, cacheWidth: 1200, fit: BoxFit.contain, ... errorBuilder: ...)`
- `lib/features/dive_logs/dive_log_detail_screen.dart:905` — `Image.network(url, cacheWidth: 240, width: 104, height: 104, fit: BoxFit.cover, ... errorBuilder: ...)`
- `lib/features/operators/operator_detail_screen.dart:405` — `Image.network(photoUrl, cacheWidth: 900, height: 160, width: double.infinity, fit: BoxFit.cover, ... errorBuilder: ...)`
- `lib/features/profile/my_photos_screen.dart:174` — `Image.network(url, cacheWidth: 600, fit: BoxFit.cover, ... errorBuilder: ...)`
- `lib/features/profile/public_profile_screen.dart:493` — `itemBuilder: (context, i) => Image.network(urls[i], cacheWidth: 600, fit: BoxFit.cover, ... errorBuilder: ...)`
- `lib/features/social/social_feed_screen.dart:200` — `Image.network(photoUrl, cacheWidth: 900, height: 220, width: double.infinity, fit: BoxFit.cover, ... errorBuilder: ...)`
- `lib/features/social/social_feed_screen.dart:370` — `Image.network(url, cacheWidth: 1200, fit: BoxFit.contain, ... errorBuilder: ...)`

Two `CachedNetworkImage` calls lack a placeholder:

- `lib/features/dive_logs/dive_log_detail_screen.dart:753` — `CachedNetworkImage(imageUrl: imageUrl, fit: BoxFit.cover, errorWidget: ...)` (48×48 avatar, no placeholder)
- `lib/features/profile/profile_screen.dart:306` — `CachedNetworkImage(imageUrl: badge.iconUrl!, width: 20, height: 20, fit: BoxFit.cover)` (no placeholder, no error)

## The fix

New file `lib/core/widgets/app_network_image.dart`. It keeps `Image.network` on purpose: the app's photos are served without CORS headers and rely on the HTML `<img>` fallback on web (`webHtmlElementStrategy`). It adds the placeholder and the fade the article asks for, and forwards any bespoke error widget:

```dart
import 'package:material_ui/material_ui.dart';

/// Network image with a calm loading state: a flat placeholder while bytes
/// arrive, a 200 ms fade-in, and a quiet broken-image glyph on failure.
/// Built on `Image.network` so the web HTML <img> fallback still works.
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
```

At each of the ten locations the change is a rename: `Image.network(` becomes `AppNetworkImage(` and every existing named argument stays exactly as it is (`cacheWidth`, `width`, `height`, `fit`, `webHtmlElementStrategy`, `errorBuilder`). The wrapper accepts all of them.

For the two `CachedNetworkImage` calls, add a placeholder that matches the surrounding surface:

```dart
// lib/features/dive_logs/dive_log_detail_screen.dart:753 — target (keep errorWidget)
CachedNetworkImage(
  imageUrl: imageUrl,
  fit: BoxFit.cover,
  placeholder: (_, __) => SpeciesThumb(width: 48, height: 48, variant: variant),
  errorWidget: (_, __, ___) =>
      SpeciesThumb(width: 48, height: 48, variant: variant),
),
```

```dart
// lib/features/profile/profile_screen.dart:306 — target
CachedNetworkImage(
  imageUrl: badge.iconUrl!,
  width: 20,
  height: 20,
  fit: BoxFit.cover,
  placeholder: (_, __) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
  ),
  errorWidget: (_, __, ___) => Icon(
    Icons.broken_image_outlined,
    size: 16,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  ),
),
```

## Steps

1. Create `lib/core/widgets/app_network_image.dart` exactly as above.
2. In each of the 8 files under "Where", add the import `../../core/widgets/app_network_image.dart` (use `../core/...` for `lib/core/widgets/photo_viewer.dart`; adjust depth in nested `widgets/` folders).
3. Rename each of the ten `Image.network(` calls to `AppNetworkImage(`. Change nothing else.
4. Add the two `placeholder:`/`errorWidget:` blocks to the two `CachedNetworkImage` calls as shown.

## Check it

- `dart analyze` exits clean.
- `grep -c "Image.network(" lib/core/widgets/photo_viewer.dart` → 0.
- `grep -c "AppNetworkImage(" lib/features/social/social_feed_screen.dart` → 2.
- `grep -c "AppNetworkImage(" lib/features/profile/public_profile_screen.dart` → 1.
- `grep -c "placeholder:" lib/features/profile/profile_screen.dart` → at least 1 (the badge).
- Manual: open a dive log with photos on a throttled connection; a flat tile holds the space, then the photo fades in. Kill the network and open the same log; the quiet broken-image glyph shows, not a grey void.

## Don't touch

- The already-correct `CachedNetworkImage` calls in `life_list`, `species_detail`, `species_browser`, `species_quiz`, `sighting_photo_gallery`, `sightings_feed`, `parallax_hero_photo`, `badge_detail`: they already have placeholder and error.
- `SpeciesThumb` (the deliberate "no photo yet" art) and the ContourPainter fallbacks.
- No new dependency.

## STOP if

- A location in "Where" no longer passes `Image.network` (it may have been migrated already).
- An `Image.network` call passes `loadingBuilder` or `frameBuilder` (the wrapper would duplicate them): report that location instead of editing.
- A check fails twice.

## When you're done

Photos hold a flat tile and fade in instead of popping. Open a dive log on a throttled connection.
