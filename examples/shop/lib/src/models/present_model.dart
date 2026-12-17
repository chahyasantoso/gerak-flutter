import 'dart:collection';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'materials.dart' show colourOf;

/// Where the present's model is in the app's assets.
const presentAsset = 'assets/models/present.glb';

/// How much bigger than its model the present stands, so a toy shrunk into it fits.
const presentScale = 1.25;

/// The present's width, and the height of its middle, in scene units at [presentScale].
const presentWidth = 0.5 * presentScale;
const presentMiddle = 0.21 * presentScale;

/// The gift box a toy goes into the sack in, from tool/blender/present.py: the box, its lid on
/// top and the bow on the lid, each a node the motion moves. Meshes named "paint ..." take the
/// toy's colour; the ribbon and the bow stay gold.
final class PresentModel {
  final Node root;
  final Node box;
  final Node lid;
  final Node bow;
  final List<PhysicallyBasedMaterial> paint;

  const PresentModel({
    required this.root,
    required this.box,
    required this.lid,
    required this.bow,
    required this.paint,
  });

  /// Gives the box and the lid the colour [rgb] (0xRRGGBB, as its swatch shows it), keeping its
  /// alpha.
  void paintWith(int rgb) {
    for (final material in paint) {
      material.baseColorFactor = colourOf(rgb)..a = material.baseColorFactor.a;
    }
  }
}

/// The present, read from the app's assets, or [bundle]. Needs Flutter GPU. Each call makes a
/// new one, with its own materials.
Future<PresentModel> loadPresent({AssetBundle? bundle}) async {
  final data = await (bundle ?? rootBundle).load(presentAsset);
  final imported = await Node.fromGlbBytes(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
  Node part(String name) =>
      imported.getChildByName(name) ??
      (throw StateError('present: its model has no node named "$name"'));
  final paint = LinkedHashSet<PhysicallyBasedMaterial>.identity();
  void visit(Node node) {
    if (node.name.startsWith('paint')) {
      for (final primitive
          in node.mesh?.primitives ?? const <MeshPrimitive>[]) {
        final material = primitive.material;
        if (material is PhysicallyBasedMaterial) paint.add(material);
      }
    }
    node.children.forEach(visit);
  }

  visit(imported);
  return PresentModel(
    root: Node(name: 'present model')
      ..scale = vm.Vector3.all(presentScale)
      ..add(imported),
    box: part('box'),
    lid: part('lid'),
    bow: part('bow'),
    paint: paint.toList(),
  );
}
