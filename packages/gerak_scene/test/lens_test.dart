import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_scene/gerak_scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

void main() {
  // flutter_scene works in float32, so agreement is to a thousandth of a px.
  test(
    'agrees with flutter_scene\'s own projection for random cameras and points',
    () {
      final rand = seeded(42);
      double range(double min, double max) => min + (max - min) * rand();
      var checked = 0;
      for (var i = 0; i < 20; i++) {
        final size = Size(
          range(320, 1600).roundToDouble(),
          range(240, 1000).roundToDouble(),
        );
        final camera = PerspectiveCamera(
          position: vm.Vector3(range(-5, 5), range(-4, 4), range(-12, 12)),
          target: vm.Vector3(range(-2, 2), range(-2, 2), range(-2, 2)),
          fovRadiansY: range(25, 75) * math.pi / 180,
        );
        final lens = lensOf(camera);
        expect(lens.leftHanded, isFalse);
        final stage = Stage3d(size.width, size.height);
        final forward = camera.forward.normalized();
        for (var j = 0; j < 5; j++) {
          final world =
              camera.position +
              forward * range(1.5, 15) +
              vm.Vector3(range(-2, 2), range(-2, 2), range(-1, 1));
          final ours = project3d(
            Point3d(world.x, world.y, world.z),
            lens,
            stage,
          );
          final theirs = camera.worldToScreen(world, size.toSize2D());
          expect(ours.visible, theirs != null);
          if (theirs == null) continue;
          expect(ours.x, closeTo(theirs.x, 1e-3));
          expect(ours.y, closeTo(theirs.y, 1e-3));
          expect(
            ours.depth,
            closeTo((world - camera.position).dot(forward), 1e-4),
          );

          // unproject3d lands on flutter_scene's ray through the same px.
          final back = unproject3d(
            (x: ours.x, y: ours.y),
            lens,
            stage,
            ours.depth,
          );
          expect(
            (vm.Vector3(back.x, back.y, back.z) - world).length,
            lessThan(1e-4),
          );
          final ray = camera.screenPointToRay(
            vm.Vector2(ours.x, ours.y),
            size.toSize2D(),
          );
          final toBack = vm.Vector3(back.x, back.y, back.z) - ray.origin;
          final off =
              toBack -
              ray.direction.normalized() *
                  toBack.dot(ray.direction.normalized());
          expect(off.length, lessThan(1e-4));
          checked++;
        }
      }
      expect(checked, greaterThan(80));
    },
  );

  test(
    'puts a screen point on a plane, and refuses an edge-on or behind plane',
    () {
      final camera = PerspectiveCamera(
        position: vm.Vector3(0, 2, -8),
        target: vm.Vector3(0, 0, 0),
      );
      const size = Size(800, 600);
      final floor = vm.Vector3(1.5, 0, 2);
      final screen = camera.worldToScreen(floor, size.toSize2D())!.toOffset();
      final hit = pointOnPlane(
        camera,
        screen,
        size,
        origin: vm.Vector3.zero(),
        normal: vm.Vector3(0, 1, 0),
      )!;
      expect((hit - floor).length, lessThan(1e-4));

      // A ray through the top of the view never comes down to the floor.
      expect(
        pointOnPlane(
          camera,
          Offset.zero,
          size,
          origin: vm.Vector3.zero(),
          normal: vm.Vector3(0, 1, 0),
        ),
        isNull,
      );
      // A plane through the eye that holds the ray.
      expect(
        pointOnPlane(
          camera,
          const Offset(400, 300),
          size,
          origin: camera.position,
          normal: camera.up.cross(camera.forward).normalized(),
        ),
        isNull,
      );
    },
  );

  test('refuses a projection other than perspective', () {
    expect(() => lensOf(_FlatCamera()), throwsArgumentError);
  });
}

/// A camera with a parallel projection, which a [Lens3d] cannot describe.
class _FlatCamera extends Camera {
  @override
  vm.Vector3 get position => vm.Vector3(0, 0, -5);
  @override
  vm.Vector3 get forward => vm.Vector3(0, 0, 1);
  @override
  vm.Vector3 get up => vm.Vector3(0, 1, 0);
  @override
  CameraProjection get projection =>
      OrthographicProjection(size: OrthographicSize.height(10));
  @override
  vm.Matrix4 getViewMatrix() =>
      vm.makeViewMatrix(position, vm.Vector3.zero(), up);
}
