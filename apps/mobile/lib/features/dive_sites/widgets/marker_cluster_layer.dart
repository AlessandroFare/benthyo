import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/models/enums.dart';
import '../../../core/theme/app_theme.dart';

/// Icon for a [SiteType]. Markers themselves are ink/paper stamps; the
/// icon carries the type, not a rainbow fill.
IconData siteTypeIcon(SiteType? type) {
  return switch (type) {
    SiteType.reef => Icons.grass,
    SiteType.wreck => Icons.anchor,
    SiteType.wall => Icons.format_align_right,
    SiteType.cave => Icons.circle_outlined,
    SiteType.pinnacle => Icons.landscape,
    SiteType.muck => Icons.water,
    _ => Icons.scuba_diving,
  };
}

/// Animated marker cluster that groups nearby dive sites into a single
/// visual unit. Single markers show a type icon in an ink stamp; clusters
/// show a count stamp.
///
/// The whole catalogue arrives once and is bucketed here, in map space, so a
/// zoom step costs one pass and a pan costs nothing: the landing chart works
/// the same way. Only the markers inside the frame are built.
class MarkerClusterLayer extends StatefulWidget {
  const MarkerClusterLayer({
    super.key,
    required this.markers,
    required this.onClusterTap,
    required this.onMarkerTap,
    this.selectedId,
    this.cellSize = 64,
  });

  final List<ClusterMarker> markers;
  final ValueChanged<List<ClusterMarker>> onClusterTap;
  final ValueChanged<ClusterMarker> onMarkerTap;
  final String? selectedId;

  /// Screen-space bucket size. The grid is anchored to the map, not the
  /// screen, so panning never regroups.
  final double cellSize;

  @override
  State<MarkerClusterLayer> createState() => _MarkerClusterLayerState();
}

class _MarkerClusterLayerState extends State<MarkerClusterLayer> {
  /// From here in every site is drawn on its own, as on the landing.
  static const _maxClusterZoom = 12;

  /// The catalogue in Web Mercator 0..1. Projected once per data load.
  List<double> _x = const [];
  List<double> _y = const [];
  List<ClusterMarker> _source = const [];

  /// Buckets per integer zoom, built on first use. Three levels cover a pinch
  /// in and back out; the oldest is dropped after that.
  final Map<int, List<_Group>> _levels = {};

  @override
  void initState() {
    super.initState();
    _index(widget.markers);
  }

  @override
  void didUpdateWidget(covariant MarkerClusterLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.markers, widget.markers)) _index(widget.markers);
  }

  void _index(List<ClusterMarker> markers) {
    final n = markers.length;
    final xs = List<double>.filled(n, 0);
    final ys = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final point = markers[i].point;
      xs[i] = (point.longitude + 180) / 360;
      ys[i] = _mercatorY(point.latitude);
    }
    _x = xs;
    _y = ys;
    _source = markers;
    _levels.clear();
  }

  List<_Group> _groupsAt(int zoom) {
    final cached = _levels[zoom];
    if (cached != null) return cached;
    final groups = <_Group>[
      for (final cell in bucketByWorldCell(_x, _y, zoom,
          cellSize: widget.cellSize))
        _Group.fromMercator(cell.x, cell.y, cell.ids),
    ];
    if (_levels.length >= 3) _levels.remove(_levels.keys.first);
    _levels[zoom] = groups;
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final zoom = camera.zoom.floor().clamp(0, 20);
    // The frame in normalised Mercator, with a margin so a marker just off
    // screen is already built when it slides in.
    final world = 256.0 * math.pow(2, camera.zoom).toDouble();
    final halfX = camera.size.x / 2 / world * 1.15;
    final halfY = camera.size.y / 2 / world * 1.15;
    final centerX = (camera.center.longitude + 180) / 360;
    final centerY = _mercatorY(camera.center.latitude);

    bool inFrame(double x, double y) {
      var dx = x - centerX;
      if (dx > 0.5) dx -= 1;
      if (dx < -0.5) dx += 1;
      return dx.abs() <= halfX && (y - centerY).abs() <= halfY;
    }

    final markers = <Marker>[];
    if (zoom >= _maxClusterZoom) {
      for (var i = 0; i < _source.length; i++) {
        if (!inFrame(_x[i], _y[i])) continue;
        markers.add(_markerFor([_source[i]], _source[i].point));
      }
    } else {
      for (final group in _groupsAt(zoom)) {
        if (!inFrame(group.x, group.y)) continue;
        markers.add(
          _markerFor(
            [for (final i in group.ids) _source[i]],
            LatLng(group.lat, group.lng),
          ),
        );
      }
    }
    return MarkerLayer(markers: markers);
  }

  Marker _markerFor(List<ClusterMarker> items, LatLng point) {
    final count = items.length;
    final isCluster = count > 1;
    final selected = !isCluster && items.first.id == widget.selectedId;
    // A cluster box is its bubble, with a thumb-sized floor; the single dot
    // keeps a 44 px target even though it draws at 15 px.
    final size = selected ? 64.0 : (isCluster && count >= 200 ? 48.0 : 44.0);
    return Marker(
      width: size,
      height: size,
      point: point,
      child: _ClusterBubble(
        cluster: _Cluster(items),
        selected: selected,
        onTap: () {
          if (isCluster) {
            widget.onClusterTap(items);
          } else {
            widget.onMarkerTap(items.first);
          }
        },
      ),
    );
  }
}

double _mercatorY(double lat) {
  final sinLat = math.sin(lat * math.pi / 180).clamp(-0.9999, 0.9999);
  return 0.5 - math.log((1 + sinLat) / (1 - sinLat)) / (4 * math.pi);
}

/// Groups normalised Web Mercator points by the cell they fall in at [zoom],
/// and places each group at the cell's centre rather than at its members'
/// average: two neighbouring cells can have averages a few pixels apart, and
/// the bubbles would then overlap.
///
/// The grid is anchored to the map, so panning never changes a group: only a
/// zoom step does. One pass, O(n), with an integer key. The x and y lists are
/// kept apart so a zoom step does not allocate a point per site.
@visibleForTesting
List<WorldCell> bucketByWorldCell(
  List<double> xs,
  List<double> ys,
  int zoom, {
  double cellSize = 64,
}) {
  // The world is 256 * 2^zoom px; one bucket is cellSize px across.
  final cells = (256 * (1 << zoom) / cellSize).round();
  final buckets = <int, List<int>>{};
  for (var i = 0; i < xs.length; i++) {
    final cx = (xs[i] * cells).floor().clamp(0, cells - 1);
    final cy = (ys[i] * cells).floor().clamp(0, cells - 1);
    (buckets[cx * cells + cy] ??= <int>[]).add(i);
  }
  return [
    for (final entry in buckets.entries)
      WorldCell(
        x: (entry.key ~/ cells + 0.5) / cells,
        y: (entry.key % cells + 0.5) / cells,
        ids: entry.value,
      ),
  ];
}

class _Group {
  _Group.fromMercator(this.x, this.y, this.ids)
      : lat = _mercatorLat(y),
        lng = x * 360 - 180;

  final double lat;
  final double lng;
  final List<int> ids;
  final double x;
  final double y;
}

double _mercatorLat(double y) {
  return math.atan(_sinh(math.pi * (1 - 2 * y))) * 180 / math.pi;
}

double _sinh(double v) => (math.exp(v) - math.exp(-v)) / 2;

/// One cell of the clustering grid: its centre in normalised Web Mercator and
/// the indices of the sites that fell in it.
@visibleForTesting
class WorldCell {
  const WorldCell({required this.x, required this.y, required this.ids});
  final double x;
  final double y;
  final List<int> ids;
}

class ClusterMarker {
  const ClusterMarker({
    required this.id,
    required this.point,
    this.label,
    this.siteType,
    this.depthM,
  });
  final String id;
  final LatLng point;
  final String? label;
  final SiteType? siteType;
  final double? depthM;
}

class _Cluster {
  _Cluster(this.items);
  final List<ClusterMarker> items;
  // Derived, never passed: a count that disagrees with the members is how a
  // group of one ended up drawn as a "1" bubble.
  int get count => items.length;
  bool get isCluster => items.length > 1;
}

class _ClusterBubble extends StatefulWidget {
  const _ClusterBubble({
    required this.cluster,
    required this.onTap,
    this.selected = false,
  });
  final _Cluster cluster;
  final VoidCallback onTap;
  final bool selected;

  @override
  State<_ClusterBubble> createState() => _ClusterBubbleState();
}

class _ClusterBubbleState extends State<_ClusterBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _scale = Tween<double>(begin: 0.75, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack),
    );
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(covariant _ClusterBubble old) {
    super.didUpdateWidget(old);
    if (old.cluster.count != widget.cluster.count) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.cluster;
    final first = c.items.first;
    final label = c.isCluster
        ? '${c.count} dive sites. Tap to zoom in.'
        : '${first.label ?? 'Dive site'}. ${first.siteType?.label ?? ''}';

    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        // The visible sounding is a 15px dot; the tap target is the whole
        // marker cell, so a finger does not have to land on the dot itself.
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _scale,
          builder: (ctx, child) => Transform.scale(
            scale: _scale.value,
            child: child,
          ),
          child: c.isCluster
              ? _ClusterStamp(count: c.count)
              : _SingleMarker(
                  siteType: first.siteType,
                  depthM: first.depthM,
                  selected: widget.selected,
                ),
        ),
      ),
    );
  }
}

// ── Single-site marker ─────────────────────────────────────────────────────────

/// A sounding: a small aqua fix on the chart. The selected site becomes a ring
/// carrying its depth, which is the one quantity the splice is about.
class _SingleMarker extends StatelessWidget {
  const _SingleMarker({
    this.siteType,
    this.depthM,
    this.selected = false,
  });
  final SiteType? siteType;
  final double? depthM;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (selected) {
      final depth = depthM == null ? null : depthM!.round();
      return Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF0D4D59),
          border: Border.all(color: Colors.white, width: 3),
        ),
        alignment: Alignment.center,
        child: Text(
          depth?.toString() ?? '',
          style: text.displaySmall?.copyWith(
            fontSize: 18,
            height: 1,
            color: AppColors.chartInk,
          ),
        ),
      );
    }
    return Center(
      child: Container(
        width: 15,
        height: 15,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.data,
          border: Border.all(color: const Color(0xFF041820), width: 2.5),
          boxShadow: [
            BoxShadow(
              color: AppColors.data.withValues(alpha: 0.35),
              blurRadius: 0,
              spreadRadius: 2.5,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Cluster bubble ─────────────────────────────────────────────────────────────

class _ClusterStamp extends StatelessWidget {
  const _ClusterStamp({required this.count});
  final int count;

  /// `1234` → `1,234`: the landing prints the real number, and a wall of
  /// "99+" bubbles tells the diver nothing about where the sites are.
  static String label(int n) {
    final digits = '$n';
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final large = count >= 200;
    final size = large ? 48.0 : 38.0;
    return Center(
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF06343E).withValues(alpha: 0.94),
          border: Border.all(color: AppColors.data, width: large ? 2 : 1.5),
          boxShadow: [
            BoxShadow(
              color: AppColors.data.withValues(alpha: 0.18),
              blurRadius: 0,
              spreadRadius: large ? 5 : 4,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label(count),
            maxLines: 1,
            style: text.displaySmall?.copyWith(
              fontSize: large ? 15 : 13,
              height: 1,
              color: AppColors.chartInk,
            ),
          ),
        ),
      ),
    );
  }
}
