import 'package:benthyo/features/dive_sites/widgets/marker_cluster_layer.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Normalised Web Mercator. At zoom 2 the world is 16 cells wide, so one
  // cell is 0.0625 across.
  test('groups points that share a world cell', () {
    final cells = bucketByWorldCell(
      [0.50, 0.51, 0.80],
      [0.50, 0.51, 0.20],
      2,
    );

    expect(cells.length, 2);
    expect(cells.any((cell) => cell.ids.length == 2), isTrue);
    expect(cells.expand((cell) => cell.ids).length, 3);
  });

  test('separates points one cell apart', () {
    final cells = bucketByWorldCell(
      [0.50, 0.57, 0.64],
      [0.50, 0.50, 0.50],
      2,
    );

    expect(cells.length, 3);
    expect(cells.every((cell) => cell.ids.length == 1), isTrue);
  });

  test('places a cell at its centre, so neighbours never overlap', () {
    // Two points at opposite edges of one cell must not pull the bubble to
    // either edge: the bubble sits at 0.5 cell.
    final cells = bucketByWorldCell([0.501, 0.561], [0.50, 0.50], 2);

    expect(cells.length, 1);
    expect(cells.single.x, closeTo(0.53125, 1e-9));
    expect(cells.single.y, closeTo(0.53125, 1e-9));
  });

  test('the same points group the same way at the same zoom', () {
    final a = bucketByWorldCell([0.10, 0.11, 0.90], [0.10, 0.11, 0.90], 5);
    final b = bucketByWorldCell([0.10, 0.11, 0.90], [0.10, 0.11, 0.90], 5);

    expect(a.length, b.length);
    expect(
      a.map((cell) => cell.ids.length).toList()..sort(),
      b.map((cell) => cell.ids.length).toList()..sort(),
    );
  });

  test('keeps an empty list empty', () {
    expect(bucketByWorldCell(const [], const [], 2), isEmpty);
  });

  group('label collider', () {
    const frame = Rect.fromLTRB(0, 0, 390, 800);

    test('names far apart are all placed', () {
      final collider = LabelCollider(frame);

      expect(collider.place('Blue Hole', const Offset(80, 200)), isTrue);
      expect(collider.place('HMS Comet', const Offset(300, 600)), isTrue);
    });

    test('a name that would print over a placed one is dropped', () {
      final collider = LabelCollider(frame);

      expect(collider.place('HMS Russell', const Offset(100, 300)), isTrue);
      // Same row, 12 px to the right: the chips would overlap.
      expect(collider.place('HMS Nasturtium', const Offset(112, 300)), isFalse);
    });

    test('a name is dropped rather than drawn clipped by the edge', () {
      final collider = LabelCollider(frame);

      expect(collider.place('HMS Southampton', const Offset(8, 300)), isFalse);
      expect(collider.place('HMS Southampton', const Offset(200, 300)), isTrue);
    });

    test('a site with no name never prints a chip', () {
      expect(LabelCollider(frame).place('', const Offset(200, 300)), isFalse);
    });
  });
}
