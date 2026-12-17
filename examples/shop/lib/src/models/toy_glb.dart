import 'dart:collection';
import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter_scene/scene.dart';
import 'package:gerak/gerak.dart' show Pose;

import 'toy_model.dart';

/// What the app adds to a toy's Blender file: which of its nodes are the parts the motion moves,
/// and how far each pulls out in the exploded view.
final class ToySpec {
  /// Names of nodes in the model, as its script in tool/blender names them.
  final List<String> parts;

  /// As [ToyModel.exploded].
  final Map<String, Pose> exploded;

  const ToySpec({required this.parts, this.exploded = const {}});
}

/// Where toy [id]'s model is in the app's assets.
String modelAsset(String id) => 'assets/models/$id.glb';

/// Toy [id]'s model, from the glTF binary its Blender script wrote. Needs Flutter GPU.
///
/// The parts are the nodes [spec] names. A node named "hotspot <Label>" marks a hotspot on its
/// parent. Meshes named "paint ..." take the colourway.
///
/// flutter_scene roots a glTF file under a mirror, since glTF's axes turn the other way: inside
/// the model +z is the toy's front, and turns about x and y run the other way round from the
/// shop's own. Offsets along y and x, and turns about z, read the same as anywhere else.
Future<ToyModel> toyFromGlb(String id, Uint8List bytes, ToySpec spec) async {
  final imported = await Node.fromGlbBytes(bytes);
  final parts = <String, Node>{};
  for (final name in spec.parts) {
    final node = imported.getChildByName(name);
    if (node == null) {
      throw StateError('toy "$id": its model has no node named "$name"');
    }
    parts[name] = node;
  }
  final hotspots = <Hotspot>[];
  final paint = LinkedHashSet<PhysicallyBasedMaterial>.identity();
  void visit(Node node, Node? parent) {
    if (parent != null && node.name.startsWith('hotspot ')) {
      hotspots.add(
        Hotspot(
          parent.name,
          node.localTransform.getTranslation(),
          node.name.substring('hotspot '.length),
        ),
      );
    }
    if (node.name.startsWith('paint')) {
      for (final primitive
          in node.mesh?.primitives ?? const <MeshPrimitive>[]) {
        final material = primitive.material;
        if (material is PhysicallyBasedMaterial) paint.add(material);
      }
    }
    for (final child in node.children) {
      visit(child, node);
    }
  }

  visit(imported, null);
  return ToyModel(
    id: id,
    root: Node(name: id)..add(imported),
    parts: parts,
    exploded: spec.exploded,
    hotspots: hotspots,
    paint: paint.toList(),
  );
}

/// Toy [id]'s model, read from the app's assets.
Future<ToyModel> loadToyModel(
  String id,
  ToySpec spec, {
  AssetBundle? bundle,
}) async {
  final data = await (bundle ?? rootBundle).load(modelAsset(id));
  return toyFromGlb(
    id,
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    spec,
  );
}
