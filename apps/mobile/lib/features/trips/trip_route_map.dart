import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/config/map_config.dart';
import '../../core/theme/app_theme.dart';
import '../dive_sites/widgets/dive_map_layers.dart';

/// The trip route as one chart: numbered stops in itinerary order, joined by a
/// line. Each stop shows the site's photo when it has one, with its number
/// badge on top. Not interactive — the list below the map is the way to a site.
class TripRouteMap extends StatelessWidget {
  const TripRouteMap({
    super.key,
    required this.points,
    required this.onStopTap,
    this.heroImages = const [],
  });

  /// Ordered stops: index is the itinerary position (1-based).
  final List<({int index, LatLng point})> points;

  /// Hero image per stop, parallel to [points]; null where the site has none.
  final List<String?> heroImages;

  /// Called with the tapped stop's position in [points].
  final ValueChanged<int> onStopTap;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();
    final latLngs = points.map((p) => p.point).toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: SizedBox(
        height: 220,
        child: FlutterMap(
          options: MapOptions(
            backgroundColor: AppColors.mapPanel,
            initialCenter: latLngs.first,
            initialZoom: latLngs.length > 1 ? 9 : 11,
            initialCameraFit: latLngs.length > 1
                ? CameraFit.coordinates(
                    coordinates: latLngs,
                    padding: const EdgeInsets.all(44),
                    maxZoom: 12,
                  )
                : null,
            interactionOptions:
                const InteractionOptions(flags: InteractiveFlag.none),
          ),
          children: [
            ...DiveMapLayers.basemap(DiveMapBasemap.standard),
            if (latLngs.length > 1)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: latLngs,
                    color: AppColors.data.withValues(alpha: 0.85),
                    strokeWidth: 2,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                for (var i = 0; i < points.length; i++)
                  Marker(
                    width: 36,
                    height: 36,
                    point: points[i].point,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onStopTap(i),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.chartPanel,
                                border: Border.all(
                                  color: AppColors.data,
                                  width: 1.5,
                                ),
                                image: i < heroImages.length &&
                                        heroImages[i] != null
                                    ? DecorationImage(
                                        image: CachedNetworkImageProvider(heroImages[i]!),
                                        fit: BoxFit.cover,
                                        onError: (_, __) {},
                                      )
                                    : null,
                              ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 16,
                              height: 16,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.data,
                              ),
                              child: Text(
                                '${points[i].index}',
                                style: const TextStyle(
                                  fontSize: 9,
                                  height: 1,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.chartGround,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            // Esri tiles require the credit to stay on screen.
            Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                child: Text(
                  '© ${MapConfig.basemap(DiveMapBasemap.standard).attribution ?? 'Esri'}',
                  style: const TextStyle(
                    fontSize: 9,
                    color: AppColors.chartInk3,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
