import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/map_config.dart';
import '../../../core/models/dive_site.dart';
import '../../../core/models/enums.dart';
import '../../../core/theme/app_theme.dart';
import 'dive_map_layers.dart';

/// The site on its own chart, with the way into the 3D seafloor view.
///
/// The Explore chart is a catalogue view; this is the entry point, so it sits
/// at zoom 13 with a ring for the site's footprint. The 3D view is a MapLibre
/// terrain page on the marketing site: it needs a browser canvas, so the app
/// hands it off rather than pretending to draw the seafloor in 2D.
class SiteMapPanel extends StatelessWidget {
  const SiteMapPanel({super.key, required this.site});

  final DiveSite site;

  Uri get _reliefUri {
    final depth = site.depthMax > 0 ? '&depth=${site.depthMax.round()}' : '';
    return Uri.parse(
      '${ApiConfig.landingUrl}/relief'
      '?lat=${site.location.latitude}'
      '&lng=${site.location.longitude}'
      '&name=${Uri.encodeComponent(site.name)}'
      '&kind=${Uri.encodeComponent(site.siteType.label)}'
      '$depth',
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        height: 220,
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: site.location,
                initialZoom: 13,
                minZoom: 2,
                maxZoom: 16,
                backgroundColor: const Color(0xFF0C1824),
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: [
                DiveMapLayers.basemap(DiveMapBasemap.standard),
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: site.location,
                      radius: 900,
                      useRadiusInMeter: true,
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderColor: scheme.primary.withValues(alpha: 0.7),
                      borderStrokeWidth: 1.5,
                    ),
                  ],
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: site.location,
                      width: 40,
                      height: 40,
                      child: Icon(Icons.place, color: scheme.primary, size: 32),
                    ),
                  ],
                ),
              ],
            ),
            Positioned(
              right: 10,
              bottom: 10,
              child: FilledButton.tonalIcon(
                onPressed: () {
                  launchUrl(_reliefUri, mode: LaunchMode.externalApplication);
                },
                icon: const Icon(Icons.terrain, size: 18),
                label: const Text('3D seafloor'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
