import 'dart:ui' show Offset, Size;

import 'package:flutter_scene/scene.dart';
import 'package:gerak/moves.dart'
    show Lens3d, Point3d, Stage3d, euler3dFromMatrix, degreesOf, unproject3d;
import 'package:vector_math/vector_math.dart' as vm;

/// Reads [camera]'s world position, turn and vertical field of view as a [Lens3d] for gerak's
/// `project3d`, `unproject3d` and `viewSize3d`, which then agree with what flutter_scene draws.
///
/// The lens is right-handed, as flutter_scene's camera is from 0.25: it looks along its own -z with
/// +x to the right of the view. It carries no aspect, so the stage's (the `SceneView`'s size) is used, as
/// flutter_scene does. Read it again whenever the camera moves; a motion module that cannot import
/// Flutter takes the [Lens3d] from the app. Throws an [ArgumentError] for a projection other than
/// [PerspectiveProjection].
Lens3d lensOf(Camera camera) {
  final projection = camera.projection;
  if (projection is! PerspectiveProjection) {
    throw ArgumentError.value(
      projection.runtimeType,
      'camera.projection',
      'lensOf reads a PerspectiveProjection only',
    );
  }
  // The camera looks along its own -z, with +x to the right of the view and +y up.
  final forward = camera.forward.normalized();
  final right = forward.cross(camera.up).normalized();
  final up = right.cross(forward);
  final turn = euler3dFromMatrix([
    right.x, up.x, -forward.x, //
    right.y, up.y, -forward.y,
    right.z, up.z, -forward.z,
  ]);
  final eye = camera.position;
  return Lens3d(
    x: eye.x,
    y: eye.y,
    z: eye.z,
    rotate: turn.rotate,
    rotateX: turn.rotateX,
    rotateY: turn.rotateY,
    fov: degreesOf(projection.fovRadiansY),
  );
}

/// The point on the world plane through [origin] facing [normal] that [camera] shows at [screen]
/// (logical px from the top left of a view of [viewSize]), or null when the plane is edge-on to
/// that ray or behind the camera. For putting a pointer on a floor, a wall or an object's own plane.
vm.Vector3? pointOnPlane(
  Camera camera,
  Offset screen,
  Size viewSize, {
  required vm.Vector3 origin,
  required vm.Vector3 normal,
}) {
  final lens = lensOf(camera);
  final stage = Stage3d(viewSize.width, viewSize.height);
  final near = _vector(
    unproject3d((x: screen.dx, y: screen.dy), lens, stage, 1),
  );
  final eye = camera.position;
  final direction = near - eye;
  final facing = direction.dot(normal);
  if (facing.abs() < 1e-12) return null;
  final t = (origin - eye).dot(normal) / facing;
  if (t <= 0) return null;
  return eye + direction * t;
}

vm.Vector3 _vector(Point3d p) => vm.Vector3(p.x, p.y, p.z);
