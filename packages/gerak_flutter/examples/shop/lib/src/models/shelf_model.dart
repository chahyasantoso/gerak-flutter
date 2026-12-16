import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter_scene/scene.dart';

import '../motion/festive_lights.dart' show presentNames;
import 'toy_glb.dart' show modelAsset;

/// How many glowing colours the tree's lights come in: `bulbs 0` and on.
const bulbColours = 4;

/// The Christmas shelf, made by tool/blender/shelf.py: the stand under snow, a plate for each toy,
/// the tree with its lights and star, and presents.
final class ShelfModel {
  /// The whole shelf; its top, where the toys stand, is at y = 0.
  final Node root;

  /// The tree with its lights and star, its origin at the foot of its trunk.
  final Node tree;

  /// The star on top of the tree, its origin at its centre.
  final Node star;

  /// The tree's lights, one node per colour.
  final List<Node> bulbs;

  /// Each present, by its name in [presentNames], its origin in the middle of its base.
  final Map<String, Node> presents;

  /// The turntable a product page stands its toy on, its top at its origin; it waits inside the
  /// shelf until the stage takes it out. Null in a shelf file made before it had one.
  final Node? turntable;

  const ShelfModel(
    this.root,
    this.tree,
    this.star,
    this.bulbs,
    this.presents, {
    this.turntable,
  });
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
    named('tree'),
    named('star'),
    [for (var i = 0; i < bulbColours; i++) named('bulbs $i')],
    {for (final name in presentNames) name: named(name)},
    turntable: imported.getChildByName('turntable'),
  );
}
