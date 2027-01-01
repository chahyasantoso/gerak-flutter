import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Size;

import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_scene/gerak_scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Projects [world] through [camera.getViewTransform] into logical px of [view].
Offset _project(Camera camera, vm.Vector3 world, Size view) {
  final clip = camera
      .getViewTransform(view.toSize2D())
      .transform(vm.Vector4(world.x, world.y, world.z, 1));
  expect(clip.w, greaterThan(0));
  return Offset(
    (clip.x / clip.w + 1) * 0.5 * view.width,
    (1 - clip.y / clip.w) * 0.5 * view.height,
  );
}

void _expectSamePicture(
  Camera full,
  Size view,
  Rect part,
  List<vm.Vector3> points,
) {
  final sub = cameraOnPart(full, view: view, part: part);
  final scale = math.max(view.width, view.height);
  final tol = 1e-6 * scale;
  for (final world in points) {
    final inFull = _project(full, world, view);
    final inPart = _project(sub, world, part.size);
    expect(inPart.dx + part.left, closeTo(inFull.dx, tol));
    expect(inPart.dy + part.top, closeTo(inFull.dy, tol));
  }
}

void main() {
  group('cameraOnPart', () {
    final cameras = <String, Camera>{
      'straight': PerspectiveCamera(
        position: vm.Vector3(0, 0, 6),
        target: vm.Vector3(0, 0, 0),
        fovRadiansY: 45 * math.pi / 180,
        fovNear: 0.2,
        fovFar: 500,
      ),
      'turned': PerspectiveCamera(
        position: vm.Vector3(3.5, 2.2, 5.1),
        target: vm.Vector3(-0.7, 0.4, -1.2),
        fovRadiansY: 60 * math.pi / 180,
        fovNear: 0.5,
        fovFar: 200,
      ),
      'rolled up': PerspectiveCamera(
        position: vm.Vector3(-2.0, 3.0, 4.5),
        target: vm.Vector3(0.5, -0.5, 0.0),
        up: vm.Vector3(0.3, 0.9, -0.2).normalized(),
        fovRadiansY: 38 * math.pi / 180,
        fovNear: 0.1,
        fovFar: 1000,
      ),
    };

    final worldPoints = <vm.Vector3>[
      vm.Vector3(0, 0, 0),
      vm.Vector3(1.2, -0.8, 0.5),
      vm.Vector3(-1.5, 1.1, -0.7),
      vm.Vector3(0.4, 0.6, 1.3),
      vm.Vector3(-0.6, -1.2, -1.4),
    ];

    const views = <Size>[Size(412, 915), Size(1280, 720)];

    for (final entry in cameras.entries) {
      test('${entry.key}: middle, edge, and partly outside parts match', () {
        final cam = entry.value;
        for (final view in views) {
          final parts = <Rect>[
            Rect.fromLTWH(view.width * 0.25, view.height * 0.3, 180, 240),
            Rect.fromLTWH(0, 0, 160, 200),
            Rect.fromLTWH(view.width - 140, view.height - 190, 140, 190),
            Rect.fromLTWH(-40, 50, 200, 220),
            Rect.fromLTWH(view.width - 80, view.height - 60, 200, 180),
          ];
          for (final part in parts) {
            _expectSamePicture(cam, view, part, worldPoints);
          }
        }
      });
    }

    test('stands where the camera does, sees as far, and goes along', () {
      const view = Size(400, 800);
      const part = Rect.fromLTWH(50, 100, 200, 250);
      final cam = PerspectiveCamera(
        position: vm.Vector3(1, 2, 3),
        target: vm.Vector3(-1, 0, 0),
        up: vm.Vector3(0.1, 0.99, 0).normalized(),
        fovNear: 0.25,
        fovFar: 420,
      );
      final sub = cameraOnPart(cam, view: view, part: part);
      expect(sub.position, cam.position);
      expect(sub.forward, cam.forward);
      expect(sub.up, cam.up);
      final seen = OffAxisProjection.fromMatrix(
        sub.projection.getProjectionMatrix(1),
      );
      expect(seen.near, closeTo(.25, 1e-6));
      expect(seen.far, closeTo(420, .1));

      cam.position = vm.Vector3(2, 1, 4);
      expect(sub.position, vm.Vector3(2, 1, 4));
      _expectSamePicture(cam, view, part, worldPoints);
    });

    test('moves by the same jitter as any camera, not an enlarged one', () {
      const view = Size(400, 800);
      const part = Rect.fromLTWH(50, 100, 100, 200);
      final sub = cameraOnPart(cameras['turned']!, view: view, part: part);
      final jitter = vm.Vector2(.01, -.02);
      final world = vm.Vector4(.4, .6, 1.3, 1);
      vm.Vector4 clip(vm.Vector2? by) => sub
          .getViewTransform(part.size.toSize2D(), jitter: by)
          .transform(world.clone());
      final still = clip(null), moved = clip(jitter);
      expect(moved.x / moved.w - still.x / still.w, closeTo(.01, 1e-6));
      expect(moved.y / moved.w - still.y / still.w, closeTo(-.02, 1e-6));
    });

    test('a part that is the whole view gives the same picture', () {
      final cam = cameras['turned']!;
      const view = Size(412, 915);
      _expectSamePicture(cam, view, Offset.zero & view, worldPoints);
    });

    test('a part of a part matches', () {
      final cam = cameras['rolled up']!;
      const view = Size(800, 600);
      const firstPart = Rect.fromLTWH(100, 80, 420, 360);
      const innerPart = Rect.fromLTWH(60, 40, 180, 200);
      final firstCam = cameraOnPart(cam, view: view, part: firstPart);
      _expectSamePicture(firstCam, firstPart.size, innerPart, worldPoints);
    });

    test('works for every kind of projection', () {
      final projections = <CameraProjection>[
        for (final fit in ProjectionFit.values)
          OffAxisProjection(
            tanLeft: -0.3,
            tanRight: 0.5,
            tanDown: -0.4,
            tanUp: 0.2,
            fit: fit,
          ),
        OrthographicProjection(),
        OrthographicProjection(size: const OrthographicSize.pixelsPerUnit(40)),
      ];
      for (final projection in projections) {
        _expectSamePicture(
          _OtherCamera(projection),
          const Size(400, 900),
          const Rect.fromLTWH(60, 120, 220, 300),
          worldPoints,
        );
      }
    });

    test('throws for a view or a part that has no size', () {
      final cam = cameras['straight']!;
      const okView = Size(400, 600);
      const okPart = Rect.fromLTWH(10, 20, 100, 100);

      expect(
        () => cameraOnPart(cam, view: Size.zero, part: okPart),
        throwsArgumentError,
      );
      expect(
        () => cameraOnPart(cam, view: const Size(400, 0), part: okPart),
        throwsArgumentError,
      );
      expect(
        () => cameraOnPart(cam, view: okView, part: Rect.zero),
        throwsArgumentError,
      );
      expect(
        () => cameraOnPart(
          cam,
          view: okView,
          part: const Rect.fromLTWH(10, 20, -5, 10),
        ),
        throwsArgumentError,
      );
    });
  });

  group('partInWholeDots', () {
    for (final ratio in [1.0, 2.625, 3.0]) {
      test('at $ratio dots to a px: whole dots, and the same number of them '
          'wherever it is', () {
        final size = Size(610.5 / ratio, 200.2 / ratio);
        for (var at = -3.0; at < 40; at += .37) {
          final part = Offset(at, at * 2) & size;
          final drawn = partInWholeDots(part, pixelRatio: ratio);
          for (final (edge, asked) in [
            (drawn.left, part.left),
            (drawn.top, part.top),
          ]) {
            expect(edge * ratio, closeTo((edge * ratio).round(), 1e-9));
            expect((asked - edge) * ratio, inInclusiveRange(-.0011, 1));
          }
          // What the scene makes of it, which rounds up.
          expect((drawn.width * ratio).ceil(), 611);
          expect((drawn.height * ratio).ceil(), 201);
          expect(drawn.width * ratio, closeTo(611, .0011));
        }
      });

      test(
        'pixelRatio $ratio: already-whole sizes keep the same dot count',
        () {
          final part = Rect.fromLTWH(
            16 / ratio,
            24 / ratio,
            610 / ratio,
            400 / ratio,
          );
          final snapped = partInWholeDots(part, pixelRatio: ratio);
          expect((snapped.width * ratio).ceil(), 610);
          expect((snapped.height * ratio).ceil(), 400);
          // Once more changes nothing.
          final again = partInWholeDots(snapped, pixelRatio: ratio);
          expect(again.width, closeTo(snapped.width, 1e-9));
          expect(again.left, closeTo(snapped.left, 1e-9));
          expect(snapped.left * ratio, closeTo(16, 1e-9));
          expect(snapped.top * ratio, closeTo(24, 1e-9));
        },
      );
    }

    test('throws ArgumentError for empty part or bad pixelRatio', () {
      expect(
        () => partInWholeDots(Rect.zero, pixelRatio: 2.0),
        throwsArgumentError,
      );
      expect(
        () => partInWholeDots(const Rect.fromLTWH(0, 0, 10, 10), pixelRatio: 0),
        throwsArgumentError,
      );
      expect(
        () =>
            partInWholeDots(const Rect.fromLTWH(0, 0, 10, 10), pixelRatio: -1),
        throwsArgumentError,
      );
    });
  });
}

final class _OtherCamera extends Camera {
  _OtherCamera(this.projection);

  @override
  final vm.Vector3 position = vm.Vector3(0, 0, 6);

  @override
  final vm.Vector3 forward = vm.Vector3(0, 0, -1);

  @override
  final vm.Vector3 up = vm.Vector3(0, 1, 0);

  @override
  final CameraProjection projection;

  @override
  vm.Matrix4 getViewMatrix() => PerspectiveCamera(
    position: position,
    target: vm.Vector3.zero(),
    up: up,
  ).getViewMatrix();
}
