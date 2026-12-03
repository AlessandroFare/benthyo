import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/api_config.dart';
import '../../../core/config/map_config.dart';
import '../../../core/models/dive_site.dart';
import '../../../core/models/enums.dart';
import '../../../core/theme/app_theme.dart';
import '../dive_sites_providers.dart';
import 'dive_map_layers.dart';

/// The site on its own chart, with the way into the 3D view.
///
/// The Explore chart is a catalogue view; this is the entry point, so it sits
/// at zoom 13 with a ring for the site's footprint. The 3D view is a MapLibre
/// terrain page on the marketing site: it needs a browser canvas, so the app
/// hands it off rather than pretending to draw the coast in 2D.
class SiteMapPanel extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final briefing = ref.watch(siteBriefingProvider(site.id)).valueOrNull;

    final markers = <Marker>[
      Marker(
        point: site.location,
        width: 40,
        height: 40,
        child: Icon(Icons.place, color: scheme.primary, size: 32),
      ),
      if (briefing?.entryLat != null && briefing?.entryLng != null)
        _pointMarker(briefing!.entryLat!, briefing.entryLng!, Icons.login,
            'Entry', const Color(0xFF17706E),),
      if (briefing?.exitLat != null && briefing?.exitLng != null)
        _pointMarker(briefing!.exitLat!, briefing.exitLng!, Icons.logout,
            'Exit', const Color(0xFF2E6F9E),),
      if (briefing?.mooringLat != null && briefing?.mooringLng != null)
        _pointMarker(briefing!.mooringLat!, briefing.mooringLng!, Icons.anchor,
            'Mooring', const Color(0xFF9E6B2E),),
    ];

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
                backgroundColor: const Color(0xFFD9E7EC),
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: [
                ...DiveMapLayers.basemap(DiveMapBasemap.standard),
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
                  markers: markers,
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
                label: const Text('3D view'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One briefing marker: entry, exit and mooring sit beside the site pin so a
/// diver can see where to get in before the boat leaves.
Marker _pointMarker(
  double lat,
  double lng,
  IconData icon,
  String label,
  Color color,
) {
  return Marker(
    point: LatLng(lat, lng),
    width: 26,
    height: 26,
    child: Tooltip(
      message: label,
      child: Container(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        child: Icon(icon, size: 14, color: Colors.white),
      ),
    ),
  );
}
