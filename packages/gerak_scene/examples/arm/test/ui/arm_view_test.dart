import 'dart:math' as math;

import 'package:arm/src/domain/spot.dart';
import 'package:arm/src/ui/arm_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  final shoulder = vm.Vector3(-1.4, 0.4, 0);
  const sizes = [
    Size(800, 600),
    Size(1280, 720),
    Size(1920, 1080),
    Size(390, 844),
    Size(600, 900),
  ];

  vm.Vector3 inPlane(double x, double y) =>
      vm.Vector3(shoulder.x + x, shoulder.y + y, 0);

  /// Where [point] is drawn in a view of [size], failing when it is off screen or behind.
  Offset drawn(Size size, vm.Vector3 point) {
    final screen = armCamera(size, shoulder).worldToScreen(point, size);
    expect(screen, isNotNull, reason: '$point should be in front at $size');
    return screen!;
  }

  void expectInside(Size size, Offset at, String what) {
    expect(
      at.dx,
      inInclusiveRange(armMarginX - 1e-6, size.width - armMarginX + 1e-6),
      reason: '$what across, at $size',
    );
    expect(
      at.dy,
      inInclusiveRange(armMarginY - 1e-6, size.height - armMarginY + 1e-6),
      reason: '$what down, at $size',
    );
  }

  test('the whole box of the arm stays between the margins', () {
    for (final size in sizes) {
      for (final x in [armLeft, 0.0, armRight]) {
        for (final y in [armBottom, 0.0, armTop]) {
          expectInside(size, drawn(size, inPlane(x, y)), 'box at ($x, $y)');
        }
      }
    }
  });

  test('every point the arm can reach above the floor is in its box', () {
    const tip = 4.2 + 0.3;
    for (var i = 0; i < 72; i++) {
      final angle = i * math.pi / 36;
      final x = tip * math.cos(angle);
      final y = math.max(tip * math.sin(angle), floorY - 0.3);
      expect(x, inInclusiveRange(armLeft, armRight));
      expect(y, inInclusiveRange(armBottom, armTop));
    }
  });

  test('every button spot and the edges of the wander are in view', () {
    final cx = wanderCenter['x']!, cy = wanderCenter['y']!;
    final sx = wanderSwing['x']!, sy = wanderSwing['y']!;
    final targets = {
      for (final spot in Spot.values) spot.label: (spot.x, spot.y),
      for (final (dx, dy) in [(-1, -1), (-1, 1), (1, -1), (1, 1)])
        'wander $dx $dy': (cx + dx * sx, cy + dy * sy),
    };
    for (final size in sizes) {
      for (final MapEntry(key: what, value: (x, y)) in targets.entries) {
        // The ball's edges are inside the box too.
        expect(x - 0.3, greaterThan(armLeft));
        expect(x + 0.3, lessThan(armRight));
        expect(y - 0.3, greaterThan(armBottom));
        expect(y + 0.3, lessThan(armTop));
        expectInside(size, drawn(size, inPlane(x, y)), what);
      }
    }
  });

  test('the arm is not shrunk more than the window needs', () {
    for (final size in sizes) {
      final top = drawn(size, inPlane(0, armTop)).dy;
      final bottom = drawn(size, inPlane(0, armBottom)).dy;
      final left = drawn(size, inPlane(armLeft, 0)).dx;
      final right = drawn(size, inPlane(armRight, 0)).dx;
      final fillsHeight =
          top - armMarginY < 30 || size.height - armMarginY - bottom < 30;
      final fillsWidth =
          left - armMarginX < 30 || size.width - armMarginX - right < 30;
      expect(fillsHeight || fillsWidth, isTrue, reason: '$size');
    }
  });

  test('a tap lands on the point of the arm plane drawn under it', () {
    for (final size in sizes) {
      final camera = armCamera(size, shoulder);
      for (final (x, y) in [(2.6, -1.0), (0.9, 3.0), (-1.6, 2.0), (0.0, 0.0)]) {
        final screen = camera.worldToScreen(inPlane(x, y), size)!;
        final at = planePointAt(camera, screen, size, shoulder)!;
        expect(at.x, closeTo(x, 1e-3));
        expect(at.y, closeTo(y, 1e-3));
      }
    }
  });
}
