import 'dart:math' as math;

import 'package:benthyo/features/dive_sites/widgets/marker_cluster_layer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  ClusterMarker marker(String id, double lat, double lng) =>
      ClusterMarker(id: id, point: LatLng(lat, lng));

  // 0.001 degrees maps to 10 px, so markers within 0.006 degrees land in the
  // same 64 px bucket.
  math.Point<double> project(ClusterMarker m) =>
      math.Point(m.point.longitude * 10000, m.point.latitude * 10000);

  test('groups nearby markers into one screen cell', () {
    final groups = clusterMarkersByScreenCell(
      [
        marker('a', 0, 0),
        marker('b', 0, 0.001),
        marker('c', 10, 10),
      ],
      project,
    );

    expect(groups.length, 2);
    expect(groups.any((group) => group.length == 2), isTrue);
    expect(groups.expand((group) => group).length, 3);
  });

  test('separates markers one cell apart', () {
    final groups = clusterMarkersByScreenCell(
      [
        marker('a', 0, 0),
        marker('b', 0, 0.01),
        marker('c', 0, 0.02),
      ],
      project,
    );

    expect(groups.length, 3);
    expect(groups.every((group) => group.length == 1), isTrue);
  });

  test('merges groups that would overlap across a cell edge', () {
    final groups = clusterMarkersByScreenCell(
      [
        marker('a', 0, 0.0060),
        marker('b', 0, 0.0068),
      ],
      project,
    );

    expect(groups.length, 1);
    expect(groups.single.length, 2);
  });

  test('keeps an empty list empty', () {
    expect(clusterMarkersByScreenCell(const [], project), isEmpty);
  });
}
