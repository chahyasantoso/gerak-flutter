import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:vector_math/vector_math_64.dart';

/// A card of [size] bent around an upright cylinder of [radius], as a grid of [columns] by [rows]
/// cells. The card's middle column stays where a flat card would be; its sides wrap back, away from
/// the viewer, toward the cylinder's axis behind it. Plain math: [project] puts the grid on screen
/// through a card's matrix, and [locate] traces a screen point back to the spot on the flat card.
final class BentMesh {
  final Size size;
  final double radius;
  final int columns;
  final int rows;

  /// The grid's points on the bent card, in the card's own box (x right, y down, z toward the
  /// viewer), row by row.
  final List<Vector3> points;

  /// The same points on the flat card: where each one samples the card's picture.
  final List<Offset> flat;

  /// Two triangles per cell, as indices into [points].
  final Uint16List triangles;

  BentMesh(this.size, {required this.radius, this.columns = 16, this.rows = 4})
    : assert(radius > 0 && columns > 0 && rows > 0),
      points = [],
      flat = [],
      triangles = Uint16List(columns * rows * 6) {
    final middle = size.width / 2;
    for (var r = 0; r <= rows; r++) {
      final y = size.height * r / rows;
      for (var c = 0; c <= columns; c++) {
        final x = size.width * c / columns;
        flat.add(Offset(x, y));
        points.add(bend(Offset(x, y), middle));
      }
    }
    var i = 0;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < columns; c++) {
        final a = r * (columns + 1) + c;
        final b = a + 1;
        final d = a + columns + 1;
        final e = d + 1;
        triangles
          ..[i++] = a
          ..[i++] = b
          ..[i++] = e
          ..[i++] = a
          ..[i++] = e
          ..[i++] = d;
      }
    }
  }

  /// Where [spot] on the flat card lands on the cylinder: its distance from [middle] becomes an arc
  /// of the same length, so the card keeps its width along the curve.
  Vector3 bend(Offset spot, double middle) {
    final turn = (spot.dx - middle) / radius;
    return Vector3(
      middle + radius * math.sin(turn),
      spot.dy,
      -radius * (1 - math.cos(turn)),
    );
  }

  /// The grid's points on screen through [matrix], perspective divided.
  List<Offset> project(Matrix4 matrix) => [
    for (final point in points) projectPoint(matrix, point),
  ];

  /// The spot on the flat card under [screen], given the [projected] grid, or null when no
  /// triangle covers it. Where front and back overlap, the triangle nearest the viewer wins:
  /// [nearness] gives each grid point's depth on screen, larger is nearer.
  Offset? locate(
    Offset screen,
    List<Offset> projected, {
    List<double>? nearness,
  }) {
    Offset? best;
    var bestNear = double.negativeInfinity;
    for (var t = 0; t < triangles.length; t += 3) {
      final a = triangles[t], b = triangles[t + 1], c = triangles[t + 2];
      final weights = _barycentric(
        screen,
        projected[a],
        projected[b],
        projected[c],
      );
      if (weights == null) continue;
      final (wa, wb, wc) = weights;
      final near = nearness == null
          ? 0.0
          : wa * nearness[a] + wb * nearness[b] + wc * nearness[c];
      if (best != null && near <= bestNear) continue;
      bestNear = near;
      best = flat[a] * wa + flat[b] * wb + flat[c] * wc;
    }
    return best;
  }

  /// The screen bounds of [projected].
  static Rect bounds(List<Offset> projected) {
    var left = double.infinity, top = double.infinity;
    var right = double.negativeInfinity, bottom = double.negativeInfinity;
    for (final p in projected) {
      left = math.min(left, p.dx);
      top = math.min(top, p.dy);
      right = math.max(right, p.dx);
      bottom = math.max(bottom, p.dy);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  static (double, double, double)? _barycentric(
    Offset p,
    Offset a,
    Offset b,
    Offset c,
  ) {
    final v0 = b - a, v1 = c - a, v2 = p - a;
    final area = v0.dx * v1.dy - v1.dx * v0.dy;
    if (area.abs() < 1e-9) return null;
    final wb = (v2.dx * v1.dy - v1.dx * v2.dy) / area;
    final wc = (v0.dx * v2.dy - v2.dx * v0.dy) / area;
    final wa = 1 - wb - wc;
    const edge = -1e-6;
    if (wa < edge || wb < edge || wc < edge) return null;
    return (wa, wb, wc);
  }
}

/// [point] through [matrix] onto the screen, perspective divided.
Offset projectPoint(Matrix4 matrix, Vector3 point) {
  final v = Vector4(point.x, point.y, point.z, 1);
  matrix.transform(v);
  return Offset(v.x / v.w, v.y / v.w);
}

/// How near the viewer [point] is through [matrix]: its z before the divide, larger is nearer.
double nearnessOf(Matrix4 matrix, Vector3 point) {
  final v = Vector4(point.x, point.y, point.z, 1);
  matrix.transform(v);
  return v.z / v.w;
}

/// The matrix that takes a spot in a card's own box to the layer: the shared perspective about the
/// layer's middle, the card centred in the layer, then the node's transform about the card's middle,
/// as `Perspective`, a centred `Stack` and `Moved` do for a flat card.
Matrix4 cardMatrix({
  required Size layer,
  required Size card,
  required Matrix4? node,
  required double distance,
}) {
  final middle = layer.center(Offset.zero);
  final perspective = Matrix4.translationValues(middle.dx, middle.dy, 0)
    ..multiply(Matrix4.identity()..setEntry(3, 2, -1 / distance))
    ..multiply(Matrix4.translationValues(-middle.dx, -middle.dy, 0));
  final origin = Offset(
    (layer.width - card.width) / 2,
    (layer.height - card.height) / 2,
  );
  final half = card.center(Offset.zero);
  return perspective
    ..multiply(Matrix4.translationValues(origin.dx, origin.dy, 0))
    ..multiply(Matrix4.translationValues(half.dx, half.dy, 0))
    ..multiply(node ?? Matrix4.identity())
    ..multiply(Matrix4.translationValues(-half.dx, -half.dy, 0));
}
