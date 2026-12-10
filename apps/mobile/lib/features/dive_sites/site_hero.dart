import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Where a dive-site hero image came from, weakest last. The cascade exists
/// because a real site photo covers only a minority of the catalogue
/// (measured 2026-12-10: ~20% via Commons/iNaturalist), while the layers
/// below it are already in the database or derivable from the coordinates.
enum SiteHeroKind { sitePhoto, sightingPhoto, speciesPhoto, satellite }

class SiteHero {
  const SiteHero({
    required this.url,
    required this.kind,
    this.caption,
  });

  final String url;
  final SiteHeroKind kind;

  /// The line the About tab shows under the photo, ready to render.
  final String? caption;
}

/// First usable URL out of a `sightings.photo_urls` value (jsonb list on new
/// rows, text array on older ones).
String? firstPhotoUrl(Object? photoUrls) {
  if (photoUrls is List) {
    for (final item in photoUrls) {
      final url = item?.toString().trim() ?? '';
      if (url.isNotEmpty) return url;
    }
    return null;
  }
  if (photoUrls is String) {
    // Postgres text-array literal from older rows: {"url1","url2"}.
    final cleaned = photoUrls.replaceAll(RegExp(r'[{"}]'), '').split(',');
    for (final part in cleaned) {
      final url = part.trim();
      if (url.isNotEmpty) return url;
    }
  }
  return null;
}

/// A satellite view of the exact point, as a single Esri World Imagery export
/// image (no tile stitching, no key). This is the layer that guarantees no
/// site opens on an empty gradient: reef shape, shoreline and jetty are the
/// place, from above. The app already attributes Esri on the chart.
String satelliteHeroUrl(LatLng center) {
  final lat = center.latitude.clamp(-85.0, 85.0);
  final lng = center.longitude.clamp(-180.0, 180.0);
  const dLat = 0.011;
  final cos = math.cos(lat * math.pi / 180).abs().clamp(0.25, 1.0);
  final dLng = dLat * (900 / 506) / cos;
  String f(double v) => v.toStringAsFixed(6);
  final bbox =
      '${f(lng - dLng)},${f(lat - dLat)},${f(lng + dLng)},${f(lat + dLat)}';
  return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/'
      'MapServer/export?bbox=$bbox&bboxSR=4326&size=900,506&format=jpg&f=image';
}
