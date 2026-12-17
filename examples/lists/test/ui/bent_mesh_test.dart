import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lists/src/ui/curved/bent_mesh.dart';
import 'package:lists/src/ui/curved/curved_card_layer.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  const card = Size(196, 128);
  const layer = Size(800, 600);

  Matrix4 turned(double degrees) => Matrix4.identity()
    ..translateByVector3(Vector3(60, -20, 40))
    ..rotateY(radians(degrees));

  test('the middle column stays flat and the sides wrap back', () {
    final mesh = BentMesh(card, radius: 240, columns: 16, rows: 4);
    expect(mesh.points.length, 17 * 5);
    expect(mesh.triangles.length, 16 * 4 * 6);
    final middle = mesh.points[8];
    expect(middle.x, closeTo(card.width / 2, 1e-9));
    expect(middle.z, closeTo(0, 1e-9));
    final left = mesh.points[0], right = mesh.points[16];
    expect(left.z, lessThan(-15));
    expect(right.z, closeTo(left.z, 1e-9));
    // An arc as long as half the card spans less than half its width.
    expect(right.x - middle.x, lessThan(card.width / 2));
    expect(right.x - middle.x, greaterThan(card.width / 2 - 5));
  });

  test('a huge radius is a flat card, projected as a Moved card is', () {
    final mesh = BentMesh(card, radius: 1e9);
    final node = turned(30);
    final matrix = cardMatrix(
      layer: layer,
      card: card,
      node: node,
      distance: 900,
    );
    // The flat card as Flutter's Transform stack would place it: perspective about the layer's
    // middle, the card centred, the node about the card's middle.
    final expected = Matrix4.identity()
      ..translateByVector3(Vector3(400, 300, 0))
      ..multiply(Matrix4.identity()..setEntry(3, 2, -1 / 900))
      ..translateByVector3(Vector3(-400, -300, 0))
      ..translateByVector3(Vector3(302, 236, 0))
      ..translateByVector3(Vector3(98, 64, 0))
      ..multiply(node)
      ..translateByVector3(Vector3(-98, -64, 0));
    final projected = mesh.project(matrix);
    for (var i = 0; i < mesh.flat.length; i++) {
      final want = projectPoint(
        expected,
        Vector3(mesh.flat[i].dx, mesh.flat[i].dy, 0),
      );
      expect((projected[i] - want).distance, lessThan(1e-3));
    }
  });

  test('locate traces a screen point back to the spot on the card', () {
    final mesh = BentMesh(card, radius: 240);
    final matrix = cardMatrix(
      layer: layer,
      card: card,
      node: turned(25),
      distance: 900,
    );
    final projected = mesh.project(matrix);
    final nearness = [for (final p in mesh.points) nearnessOf(matrix, p)];
    for (final spot in const [
      Offset(20, 20),
      Offset(98, 64),
      Offset(170, 110),
      Offset(5, 120),
    ]) {
      final screen = projectPoint(matrix, mesh.bend(spot, card.width / 2));
      final back = mesh.locate(screen, projected, nearness: nearness);
      expect(back, isNotNull, reason: '$spot');
      expect((back! - spot).distance, lessThan(1.5), reason: '$spot');
    }
    expect(mesh.locate(const Offset(-500, -500), projected), isNull);
  });
}
