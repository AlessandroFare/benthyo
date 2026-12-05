# Fix: Photos re-download on the phone app

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Source**: flutter-ui-essentials, "Show network images with BetterNetworkImage"
- **Needs new dependency**: none (`cached_network_image` is already used)

## Why

`AppNetworkImage` is built on `Image.network` for one reason: the web build needs the HTML `<img>` fallback because the photo host sends no CORS headers. On the phone that trade costs disk caching — the same species photo re-downloads every session. The app already uses `cached_network_image` elsewhere; the same provider should serve the phone while the web keeps its fallback.

## Where

```dart
// lib/core/widgets/app_network_image.dart:5-9 — current
/// Network image with a calm loading state: a flat placeholder while bytes
/// arrive, a 200 ms fade-in, and a quiet broken-image glyph on failure.
/// Built on `Image.network` so the web HTML <img> fallback still works on
/// hosts that send no CORS headers.
```

## The fix

Branch on platform inside `AppNetworkImage.build`, before the `Image.network` return:

```dart
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

// inside build, before `return Image.network(`:
if (!kIsWeb) {
  return CachedNetworkImage(
    imageUrl: url,
    width: width,
    height: height,
    fit: fit,
    cacheWidth: cacheWidth,
    memCacheWidth: cacheWidth,
    placeholder: (_, __) => Container(
      width: width,
      height: height,
      color: scheme.surfaceContainerHighest,
    ),
    errorWidget: errorBuilder != null
        ? (_, __, ___) => errorBuilder!(context, Object(), StackTrace.empty)
        : (_, __, ___) => _defaultError(context),
    fadeInDuration: const Duration(milliseconds: 200),
    fadeInCurve: Curves.easeOut,
  );
}
```

Factor the existing default error into a local `_defaultError(BuildContext)` helper so both branches share it. The web branch stays byte-identical.

Mind the error-builder signature mismatch: `CachedNetworkImage.errorWidget` receives `(context, url, error)`, our `errorBuilder` is `ImageErrorWidgetBuilder`. Prefer adapting: if a caller passes a bespoke `errorBuilder`, keep the `Image.network` path for that call even on mobile (correctness over caching). State this in a code comment.

## Steps

1. Add the branch and the shared default-error helper.
2. Leave every call site untouched.

## Check it

- `dart analyze` shows no new issues above baseline.
- `grep -c "CachedNetworkImage" lib/core/widgets/app_network_image.dart` → 1.
- `flutter build web --release` succeeds (the web branch is unchanged).
- Manual on a phone: open a species, kill the app, reopen offline — the photo is there from disk. On web with throttling, the placeholder and fade still behave as before.

## Don't touch

- Call sites, CORS behaviour on web, `SpeciesThumb` fallbacks.

## STOP if

- `cacheWidth` semantics differ between the two widgets in a way that changes layout (report the call site).
- A bespoke `errorBuilder` call breaks under the branch (keep it on the `Image.network` path per the note above).
- A check fails twice.

## When you're done

Phone photos are cached after first load; the web keeps its fallback. Reopen a species offline on a phone.
