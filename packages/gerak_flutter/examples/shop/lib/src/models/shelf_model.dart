import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter_scene/scene.dart';

import 'toy_glb.dart' show modelAsset;

/// How many glowing colours the tree's lights come in: `bulbs 0` and on.
const bulbColours = 4;

/// The Christmas shelf, made by tool/blender/shelf.py: the stand under snow, a plate for each toy,
/// the tree with its lights and star, and presents.
final class ShelfModel {
  /// The whole shelf; its top, where the toys stand, is at y = 0.
  final Node root;

  /// The star on top of the tree, its origin at its centre.
  final Node star;

  /// The tree's lights, one node per colour.
  final List<Node> bulbs;

  const ShelfModel(this.root, this.star, this.bulbs);
}

/// Loads the shelf from the app's assets. Needs Flutter GPU.
Future<ShelfModel> loadShelf({AssetBundle? bundle}) async {
  final data = await (bundle ?? rootBundle).load(modelAsset('shelf'));
  final imported = await Node.fromGlbBytes(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
  Node named(String name) =>
      imported.getChildByName(name) ??
      (throw StateError('the shelf model has no node named "$name"'));
  return ShelfModel(
    Node(name: 'shelf model')..add(imported),
    named('star'),
    [for (var i = 0; i < bulbColours; i++) named('bulbs $i')],
  );
}
