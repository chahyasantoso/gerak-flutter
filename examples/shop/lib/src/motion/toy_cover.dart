import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../models/toy_model.dart';

/// Tells what the toys hide from the shelf's camera. The canvas over the 3D view is drawn after it,
/// so something on it that belongs behind a toy has to ask.
final class ToyCover {
  /// The toys as they stand now.
  final Iterable<ToyModel> Function() toys;

  /// The shelf view's camera, or null while there is no view.
  final Camera? Function() camera;

  /// The time now, in ms.
  final double Function() now;

  const ToyCover({required this.toys, required this.camera, required this.now});

  /// How long one answer of [watch] holds, in ms: about three frames. Trying a model costs too much
  /// to do for every speck in every frame.
  static const holdMs = 50.0;

  /// A toy's middle in its own space, and how far from it any of the toy may be: a toy fits a box
  /// 1.4 to a side (see [ToyModel]), with room for its moves.
  static final _middle = vm.Vector3(0, 0.7, 0);
  static const _reach = 1.5;

  /// As [hides], for one thing that moves: it looks again only once its last answer is [holdMs] old.
  bool Function(vm.Vector3 world) watch() {
    var askedAt = double.negativeInfinity;
    var hidden = false;
    return (world) {
      final now = this.now();
      if (now - askedAt >= holdMs) {
        askedAt = now;
        hidden = hides(world);
      }
      return hidden;
    };
  }

  /// Whether a toy stands between the camera and the scene's point [world].
  bool hides(vm.Vector3 world) {
    final camera = this.camera();
    if (camera is! PerspectiveCamera) return false;
    final sight = world - camera.position;
    final distance = sight.normalize();
    final ray = vm.Ray.originDirection(camera.position, sight);
    return toys().any(
      (toy) =>
          _isNear(toy, ray, distance) &&
          raycastNode(toy.root, ray, maxDistance: distance) != null,
    );
  }

  /// Whether [toy] is near enough to the first [distance] of [ray] to be worth trying its model.
  static bool _isNear(ToyModel toy, vm.Ray ray, double distance) {
    final middle = toy.root.globalTransform.transformed3(_middle);
    final along = (middle - ray.origin).dot(ray.direction);
    return along - _reach <= distance &&
        middle.distanceToSquared(ray.at(along)) <= _reach * _reach;
  }
}
