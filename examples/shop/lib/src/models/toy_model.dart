import 'package:flutter_scene/scene.dart';
import 'package:gerak/gerak.dart' show Pose;
import 'package:vector_math/vector_math.dart' as vm;

import 'materials.dart';

/// A spot on a toy that a label points at: on [part], at [at] in that part's own space.
final class Hotspot {
  /// A key of [ToyModel.parts].
  final String part;
  final vm.Vector3 at;
  final String label;

  const Hotspot(this.part, this.at, this.label);
}

/// A toy's 3D model, ready to add to a scene, from its Blender file (see `toy_glb.dart`).
///
/// The shop's rules for every toy:
/// - [root] stands on the origin: its base touches y = 0 and is centred on x = 0, z = 0. y points
///   up, the toy's front faces -z (the shop's camera looks along +z) and its right side is +x. It
///   fits in a box 1.4 wide, 1.4 deep and 1.4 tall, in scene units, and nothing pokes below y = 0.
/// - [parts] are the nodes the motion moves, by name. Each one's rest transform is its place in the
///   toy; gerak's `SceneWriter` adds its poses to that rest. The root is not a part.
/// - [exploded] is each part's offset in the exploded view: `x`, `y`, `z` in its parent's units and
///   `rotate`, `rotateX`, `rotateY` in degrees. Parts left out stay put.
/// - [hotspots] are the labels the product page pins to the toy.
/// - [paint] are the materials a colourway recolours. Each model has its own materials, so
///   recolouring or fading one toy never touches another.
final class ToyModel {
  final String id;
  final Node root;
  final Map<String, Node> parts;
  final Map<String, Pose> exploded;
  final List<Hotspot> hotspots;
  final List<PhysicallyBasedMaterial> paint;

  ToyModel({
    required this.id,
    required this.root,
    required this.parts,
    this.exploded = const {},
    this.hotspots = const [],
    this.paint = const [],
  }) {
    for (final name in [...exploded.keys, for (final h in hotspots) h.part]) {
      if (!parts.containsKey(name)) {
        throw ArgumentError('toy "$id": no part named "$name"');
      }
    }
  }

  /// Gives every [paint] material the colour [rgb] (0xRRGGBB, as its swatch shows it), keeping
  /// its alpha.
  void paintWith(int rgb) {
    final colour = colourOf(rgb);
    for (final material in paint) {
      material.baseColorFactor = colour..a = material.baseColorFactor.a;
    }
  }
}
