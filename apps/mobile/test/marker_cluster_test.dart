import 'package:benthyo/features/dive_sites/widgets/marker_cluster_layer.dart';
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
}
