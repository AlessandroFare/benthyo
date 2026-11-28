import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../../core/config/map_config.dart';

/// Builds [TileLayer] widgets for the dive exploration map.
///
/// Raster tiles are not the design: the chart is. The basemap is pushed through
/// [chartFilter] so every provider lands on the same deep water instead of four
/// different palettes, and the depth isolines stay unfiltered so they read as
/// drawn linework on top.
class DiveMapLayers {
  DiveMapLayers._();

  /// Luminance pushed to 5% red, 31% green, 36% blue: the map becomes the
  /// chart's own ground (#0D4F5C at white) instead of a photographic relief.
  static const chartFilter = ColorFilter.matrix(<double>[
    0.0106,
    0.0358,
    0.0036,
    0,
    0,
    0.0659,
    0.2217,
    0.0224,
    0,
    0,
    0.0765,
    0.2575,
    0.0260,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]);

  static Widget chartTile(
    BuildContext context,
    Widget tileWidget,
    TileImage tile,
  ) {
    return ColorFiltered(colorFilter: chartFilter, child: tileWidget);
  }

  static TileLayer basemap(
    DiveMapBasemap mode, {
    TileProvider? tileProvider,
  }) {
    final preset = MapConfig.basemap(mode);
    return TileLayer(
      urlTemplate: preset.urlTemplate,
      userAgentPackageName: 'com.benthyo.app',
      maxNativeZoom: preset.maxNativeZoom,
      subdomains: preset.subdomains,
      tileProvider: tileProvider,
      tileBuilder: chartTile,
    );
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
