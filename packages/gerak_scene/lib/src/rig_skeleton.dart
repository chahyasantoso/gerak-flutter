import 'package:flutter_scene/scene.dart';
import 'package:gerak/gerak.dart';
import 'package:gerak/rig.dart';

/// A gerak [rig] laid onto the joint nodes of a skinned model.
///
/// [rig] holds the rig's own elements, one per joint, whose poses are the 2D chain: each joint's
/// end as `x` and `y`, and its angle as `rotate`, all in the plane of the skeleton's parent. They
/// sit on stand-in nodes outside the scene. [joints] holds the elements on the model's joint nodes,
/// which turn each joint by its angle less its parent's, so the skin bends to match the chain.
final class RigSkeleton {
  /// The rig's own elements by joint name: the 2D chain, on stand-in nodes.
  final Map<String, Element<Node>> rig;

  /// The elements on the model's joint nodes by joint name, which bend the skin.
  final Map<String, Element<Node>> joints;

  const RigSkeleton._(this.rig, this.joints);

  /// Takes every element out, joints first.
  void remove() {
    for (final element in joints.values) {
      element.remove();
    }
    for (final element in rig.values) {
      element.remove();
    }
  }
}

/// Lays [spec]'s chain, driven by [driver], onto the joint nodes [jointOf] finds by joint name.
///
/// The rig works in the x-y plane of the skeleton's parent, in its units, with the first joint
/// starting at the driver's `x` and `y`. Each joint node is turned about its own z axis by
/// [turnKey] (the writer's `rotate` by default), on top of its rest turn. [rest] gives a joint's
/// rest angle in the model, relative to its parent's, in degrees, when the bone does not point
/// along its parent's x axis at rest (0 for every joint left out). A root joint is also moved by the
/// driver's `x` and `y`.
RigSkeleton rigSkeleton(
  Engine<Node> engine,
  Element<Node> driver,
  RigSpec<Node> spec,
  Node Function(String joint) jointOf, {
  String turnKey = 'rotate',
  Map<String, double> rest = const {},
}) {
  final chain = rig(engine, driver, spec, (name) => Node(name: 'rig $name'));
  final joints = <String, Element<Node>>{};
  for (final joint in spec.joints) {
    final own = chain[joint.name]!;
    final parentName = joint.parent;
    final restTurn = rest[joint.name] ?? 0;
    if (parentName == null) {
      joints[joint.name] = engine.derive(jointOf(joint.name), [own, driver], (
        poses,
      ) {
        final turn = poses[0]['rotate'] ?? 0;
        final at = poses[1];
        return {turnKey: turn - restTurn, 'x': at['x'] ?? 0, 'y': at['y'] ?? 0};
      });
    } else {
      final parent = chain[parentName]!;
      joints[joint.name] = engine.derive(jointOf(joint.name), [own, parent], (
        poses,
      ) {
        final turn = (poses[0]['rotate'] ?? 0) - (poses[1]['rotate'] ?? 0);
        return {turnKey: turn - restTurn};
      });
    }
  }
  return RigSkeleton._(Map.unmodifiable(chain), Map.unmodifiable(joints));
}

/// The node named [name] in [root]'s subtree, or a [StateError] naming what was missing.
Node jointNamed(Node root, String name) {
  if (root.name == name) return root;
  final found = root.getChildByName(name);
  if (found == null) {
    throw StateError(
      'rigSkeleton: no joint node named "$name" under "${root.name}"',
    );
  }
  return found;
}
