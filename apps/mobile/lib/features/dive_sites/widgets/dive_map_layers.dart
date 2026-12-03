import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../../core/config/map_config.dart';

/// Builds the tile layers of the dive map from the same free Esri stack the
/// landing chart uses, in the provider's own colours.
///
/// The chart used to push every basemap through a dark teal colour matrix. It
/// looked like the app and read like a blank sheet: the place labels are drawn
/// in black on the tiles, so tinting them to near-black left the diver with no
/// country, city or coast name to orient by.
class DiveMapLayers {
  DiveMapLayers._();

  /// Ocean mode is the landing's chart: the ocean base out to zoom 9 (past that
  /// Esri has no data), then real imagery, both under the same place labels.
  /// The two basemaps are swapped by [zoom] rather than stacked: the ocean base
  /// has no data past 9, and zoomed tiles of it came back as blank grey.
  static List<Widget> basemap(
    DiveMapBasemap mode, {
    double zoom = 0,
    TileProvider? tileProvider,
  }) {
    TileLayer layer(MapLayerPreset preset) => TileLayer(
          urlTemplate: preset.urlTemplate,
          userAgentPackageName: 'com.benthyo.app',
          maxNativeZoom: preset.maxNativeZoom,
          subdomains: preset.subdomains,
          tileProvider: tileProvider,
        );

    return switch (mode) {
      DiveMapBasemap.ocean => [
          // Overlap at zoom 9–9.5 so there is never a blank step between the
          // chart and the imagery.
          if (zoom < 9.5) layer(MapConfig.basemap(DiveMapBasemap.ocean)),
          if (zoom >= 9.0) layer(MapConfig.basemap(DiveMapBasemap.satellite)),
          layer(MapConfig.placeLabels),
        ],
      DiveMapBasemap.satellite => [
          layer(MapConfig.basemap(DiveMapBasemap.satellite)),
          layer(MapConfig.placeLabels),
        ],
      _ => [layer(MapConfig.basemap(mode))],
    };
  }

  static TileLayer? contours({
    required bool enabled,
    TileProvider? tileProvider,
  }) {
    if (!enabled) return null;
    const preset = MapConfig.contoursOverlay;
    return TileLayer(
      urlTemplate: preset.urlTemplate,
      userAgentPackageName: 'com.benthyo.app',
      maxNativeZoom: preset.maxNativeZoom,
      tileProvider: tileProvider,
    );
  }

  static TileLayer? seamarks({
    required bool enabled,
    TileProvider? tileProvider,
  }) {
    if (!enabled) return null;
    const preset = MapConfig.seamarksOverlay;
    return TileLayer(
      urlTemplate: preset.urlTemplate,
      userAgentPackageName: 'com.benthyo.app',
      maxNativeZoom: preset.maxNativeZoom,
      tileProvider: tileProvider,
    );
  }
}