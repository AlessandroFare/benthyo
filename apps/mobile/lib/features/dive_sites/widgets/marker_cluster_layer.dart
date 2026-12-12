import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/icons/benthyo_icons.dart';
import '../../../core/models/enums.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/num_x.dart';
import '../../../core/widgets/press_scale.dart';

/// Glyph for a [SiteType].
BenthyoGlyph siteTypeGlyph(SiteType? type) {
  return switch (type) {
    SiteType.reef => BenthyoGlyph.reef,
    SiteType.wreck => BenthyoGlyph.wreck,
    SiteType.wall => BenthyoGlyph.wall,
    SiteType.cave => BenthyoGlyph.cave,
    SiteType.pinnacle => BenthyoGlyph.wall,
    SiteType.muck => BenthyoGlyph.shell,
    _ => BenthyoGlyph.diveScuba,
  };
}

/// Marker fill per site family. Three colours, deliberately not one per
/// type: the chart would turn to confetti, and the glyph already separates
/// wall from reef. Wrecks get the coral signal — they are a different kind
/// of record with their own layer toggle — caves get violet (overhead,
/// rare), and everything else keeps the aqua data colour.
Color siteTypeMarkerColor(SiteType? type) {
  return switch (type) {
    SiteType.wreck => AppColors.signal,
    SiteType.cave => AppColors.markerCave,
    _ => AppColors.data,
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
          cellSize: widget.cellSize,))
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

    // Names are placed first-come: a name is drawn only if it clears the frame
    // and every name already placed this frame, so two wrecks a cell apart
    // never print over each other. Screens are small and site names are long;
    // without this the labels of adjacent cells run together.
    final labels = LabelCollider(
      Rect.fromLTWH(0, 0, camera.size.x, camera.size.y),
    );

    final markers = <Marker>[];
    if (zoom >= _maxClusterZoom) {
      for (var i = 0; i < _source.length; i++) {
        if (!inFrame(_x[i], _y[i])) continue;
        markers.add(
          _markerFor(
            [_source[i]],
            _source[i].point,
            showLabel: labels.place(
              _source[i].label ?? '',
              camera.getOffsetFromOrigin(_source[i].point),
            ),
          ),
        );
      }
    } else {
      for (final group in _groupsAt(zoom)) {
        if (!inFrame(group.x, group.y)) continue;
        final items = [for (final i in group.ids) _source[i]];
        final point = LatLng(group.lat, group.lng);
        markers.add(
          _markerFor(
            items,
            point,
            showLabel: items.length == 1 &&
                labels.place(
                  items.first.label ?? '',
                  camera.getOffsetFromOrigin(point),
                ),
          ),
        );
      }
    }
    return MarkerLayer(markers: markers);
  }

  Marker _markerFor(List<ClusterMarker> items, LatLng point,
      {bool showLabel = false,}) {
    final count = items.length;
    if (count > 1) {
      final size = count >= 200 ? 48.0 : 44.0;
      return Marker(
        width: size,
        height: size,
        point: point,
        child: _ClusterBubble(
          cluster: _Cluster(items),
          onTap: () => widget.onClusterTap(items),
        ),
      );
    }
    final item = items.first;
    return Marker(
      // Wider than the dot so the name has room above it; the dot stays on the
      // coordinate because the marker box is centre-aligned. Without a name the
      // box stays tight, so it never steals a neighbouring cluster's tap.
      width: showLabel ? 160 : 44,
      height: showLabel ? 72 : 44,
      point: point,
      child: _SingleMarkerCell(
        marker: item,
        selected: item.id == widget.selectedId,
        showLabel: showLabel,
        onTap: () => widget.onMarkerTap(item),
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

/// Decides which site names fit on the chart this frame. A name is a chip
/// wider than the fix it belongs to, so in a busy cell two names a few pixels
/// apart would print over each other; the first one placed keeps the space.
@visibleForTesting
class LabelCollider {
  LabelCollider(this.frame);

  /// The map viewport in logical pixels.
  final Rect frame;

  /// The chip sits this far above the fix, centred on it.
  static const double lift = 27;

  /// Still a guess, not a text measurement: a Jakarta Sans 600 name at 10.5 px.
  static const double _perChar = 5.8;
  static const double _maxWidth = 150;
  static const double _height = 18;

  final List<Rect> _taken = [];

  /// Registers the name at [dot] when it does not collide with a name already
  /// placed, and answers whether the marker should print it.
  bool place(String text, Offset dot) {
    if (text.isEmpty) return false;
    final rect = Rect.fromCenter(
      center: dot.translate(0, -lift),
      width: math.min(_maxWidth, text.length * _perChar + 16),
      height: _height,
    );
    // A name half under the edge reads as a truncated word; skip it until the
    // site is properly on screen.
    if (!frame.contains(rect.topLeft) || !frame.contains(rect.bottomRight)) {
      return false;
    }
    for (final other in _taken) {
      if (other.overlaps(rect.inflate(2))) return false;
    }
    _taken.add(rect);
    return true;
  }
}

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
    this.isCentre = false,
    this.isWreck = false,
  });
  final String id;
  final LatLng point;
  final String? label;
  final SiteType? siteType;
  final double? depthM;

  /// A dive centre pin: it has no site type or depth, and tapping it opens the
  /// centre page instead of the site preview sheet.
  final bool isCentre;
  final bool isWreck;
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
  const _ClusterBubble({required this.cluster, required this.onTap});
  final _Cluster cluster;
  final VoidCallback onTap;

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
    final kindPlural = first.isCentre
        ? 'dive centres'
        : c.items.every((m) => m.isWreck)
            ? 'wrecks'
            : c.items.any((m) => m.isWreck)
                ? 'records'
                : 'dive sites';
    final label = '${c.count.humanizedCount()} $kindPlural. Tap to zoom in.';
    // A group that is entirely wrecks (or entirely caves) wears that
    // family's colour; mixed groups stay aqua.
    final accent = c.items.every((m) => m.isWreck)
        ? AppColors.signal
        : c.items.every((m) => m.siteType == SiteType.cave)
            ? AppColors.markerCave
            : AppColors.data;

    return Semantics(
      button: true,
      label: label,
      child: PressScale(
        scale: 0.94,
        child: GestureDetector(
        // The visible sounding is a 15px dot; the tap target is the whole
        // marker cell, so a finger does not have to land on the dot itself.
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
            ? _ClusterStamp(count: c.count, accent: accent)
            : AnimatedBuilder(
                animation: _scale,
                builder: (ctx, child) => Transform.scale(
                  scale: _scale.value,
                  child: child,
                ),
                child: _ClusterStamp(count: c.count, accent: accent),
              ),
        ),
      ),
    );
  }
}

// ── Single-site marker cell (dot plus its name) ───────────────────────────────

/// One sounding with its name above it. The label is what turns a lone blue
/// speck into a place; clusters keep their count stamp.
class _SingleMarkerCell extends StatelessWidget {
  const _SingleMarkerCell({
    required this.marker,
    required this.selected,
    required this.onTap,
    this.showLabel = false,
  });

  final ClusterMarker marker;
  final bool selected;
  final VoidCallback onTap;

  /// Set by [LabelCollider]: a lone fix carries its name whenever the name
  /// clears the frame and the names already placed.
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final label = marker.label;
    return Semantics(
      button: true,
      label: marker.siteType != null
          ? '${label ?? 'Dive site'}. ${marker.siteType!.label}'
          : label ?? 'Dive site',
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (showLabel && label != null && label.isNotEmpty)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              // The name is decoration: taps belong to the dot, so neighbouring
              // labels never swallow a pin's tap.
              child: IgnorePointer(
                child: Center(child: _MarkerLabel(text: label)),
              ),
            ),
          PressScale(
            scale: 0.9,
            child: GestureDetector(
            // The visible fix is 15px; the tap target is 44px and sits only on
            // the dot, so two pins one cell apart never share a hit box.
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: _SingleMarker(
                  siteType: marker.siteType,
                  depthM: marker.depthM,
                  selected: selected,
                ),
              ),
            ),
          ),
          ),
        ],
      ),
    );
  }
}

class _MarkerLabel extends StatelessWidget {
  const _MarkerLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 150),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.chartGround.withValues(alpha: 0.84),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.data.withValues(alpha: 0.28)),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 10.5,
          height: 1.2,
          fontWeight: FontWeight.w600,
          color: AppColors.chartInk,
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
    final fill = siteTypeMarkerColor(siteType);
    return Center(
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: fill,
          border: Border.all(color: AppColors.chartGround, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: fill.withValues(alpha: 0.35),
              blurRadius: 0,
              spreadRadius: 2.5,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: BenthyoIcon(
          glyph: siteTypeGlyph(siteType),
          size: 13,
          color: AppColors.chartGround,
        ),
      ),
    );
  }
}

// ── Cluster bubble ─────────────────────────────────────────────────────────────

class _ClusterStamp extends StatelessWidget {
  const _ClusterStamp({required this.count, this.accent = AppColors.data});
  final int count;

  /// Border/glow tint: the family colour when the whole group is one kind
  /// (all wrecks, all caves), aqua otherwise. The fill stays dark so a
  /// mixed cluster never pretends to be one thing.
  final Color accent;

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
          border: Border.all(color: accent, width: large ? 2 : 1.5),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.18),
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
