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
class MarkerClusterLayer extends StatelessWidget {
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

  /// Screen-space bucket size. Clustering therefore depends on zoom, not on a
  /// fixed metre radius that behaves the same at every scale.
  final double cellSize;

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    // A server-built cell (count > 1) already stands for its own group; only
    // the single sites are grouped here, on 64px screen buckets.
    final preset = markers.where((m) => m.count > 1).toList();
    final singles = markers.where((m) => m.count <= 1).toList();
    final groups = <List<ClusterMarker>>[
      for (final marker in preset) [marker],
      ...clusterMarkersByScreenCell(
        singles,
        (m) => camera.latLngToScreenPoint(m.point),
        cellSize: cellSize,
      ),
    ];

    return MarkerLayer(
      markers: [for (final items in groups) _markerFor(items)],
    );
  }

  Marker _markerFor(List<ClusterMarker> items) {
    final centroid = _centroid(items);
    final count = items.length > 1 ? items.length : items.first.count;
    final isCluster = count > 1;
    final selected = !isCluster && items.first.id == selectedId;
    final size = selected ? 64.0 : (isCluster ? 52.0 : 44.0);
    return Marker(
      width: size,
      height: size,
      point: centroid,
      child: _ClusterBubble(
        cluster: _Cluster(centroid, items, count),
        selected: selected,
        onTap: () {
          if (isCluster) {
            onClusterTap(items);
          } else {
            onMarkerTap(items.first);
          }
        },
      ),
    );
  }
}

LatLng _centroid(List<ClusterMarker> items) {
  var lat = 0.0;
  var lng = 0.0;
  for (final m in items) {
    lat += m.point.latitude;
    lng += m.point.longitude;
  }
  return LatLng(lat / items.length, lng / items.length);
}

/// Groups markers that fall in the same [cellSize] screen bucket.
///
/// Pure and testable: pass any projector. One pass, O(n), instead of the old
/// greedy haversine pair scan.
@visibleForTesting
List<List<ClusterMarker>> clusterMarkersByScreenCell(
  List<ClusterMarker> markers,
  math.Point<double> Function(ClusterMarker) project, {
  double cellSize = 64,
}) {
  final buckets = <String, List<ClusterMarker>>{};
  for (final marker in markers) {
    final p = project(marker);
    final key = '${(p.x / cellSize).floor()}:${(p.y / cellSize).floor()}';
    buckets.putIfAbsent(key, () => <ClusterMarker>[]).add(marker);
  }

  // Bucket edges can leave two count rings almost on top of each other. Merge
  // any group whose centroid would overlap the previous one.
  final groups = <List<ClusterMarker>>[];
  final centroids = <math.Point<double>>[];
  for (final bucket in buckets.values) {
    final centre = _screenCentroid(bucket, project);
    final hit = centroids.indexWhere(
      (c) => c.distanceTo(centre) < cellSize * 0.85,
    );
    if (hit == -1) {
      groups.add([...bucket]);
      centroids.add(centre);
    } else {
      groups[hit].addAll(bucket);
      centroids[hit] = _screenCentroid(groups[hit], project);
    }
  }
  return groups;
}

math.Point<double> _screenCentroid(
  List<ClusterMarker> group,
  math.Point<double> Function(ClusterMarker) project,
) {
  var x = 0.0;
  var y = 0.0;
  for (final marker in group) {
    final p = project(marker);
    x += p.x;
    y += p.y;
  }
  return math.Point(x / group.length, y / group.length);
}

class ClusterMarker {
  const ClusterMarker({
    required this.id,
    required this.point,
    this.label,
    this.siteType,
    this.depthM,
    this.count = 1,
  });
  final String id;
  final LatLng point;
  final String? label;
  final SiteType? siteType;
  final double? depthM;

  /// Sites this marker stands for when the server already grouped them. Above
  /// 1 the marker is a count stamp whose tap zooms in.
  final int count;
}

class _Cluster {
  _Cluster(this.centroid, this.items, this.count);
  final LatLng centroid;
  final List<ClusterMarker> items;
  final int count;
  bool get isCluster => count > 1;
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

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final size = count > 99 ? 52.0 : 44.0;
    return Center(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF06343E).withValues(alpha: 0.94),
          border: Border.all(color: AppColors.data, width: 1.5),
        ),
        alignment: Alignment.center,
        child: Text(
          count > 99 ? '99+' : '$count',
          style: text.displaySmall?.copyWith(
            fontSize: count > 99 ? 15 : 18,
            height: 1,
            color: AppColors.chartInk,
          ),
        ),
      ),
    );
  }
}
