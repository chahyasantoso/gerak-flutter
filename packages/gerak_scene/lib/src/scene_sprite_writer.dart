import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_scene/scene.dart';
import 'package:gerak/gerak.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'finite.dart';

final class _Sprite {
  Pose pose;

  /// Where its `x`, `y` and `z` count from; null until it first shows.
  vm.Vector3? from;

  _Sprite(this.pose);
}

/// A writer for many small flat pictures in a 3D scene that always face the camera, such as snow,
/// smoke, sparks or coins: it draws them all in one call, where a `SceneWriter` moves a 3D node for
/// each. Whatever stands in front of one in the scene hides it. It is the 3D twin of gerak_flutter's
/// `SpriteWriter`.
///
/// The pictures are the cells of one [texture], a grid of [columns] by [rows]. Add [node] to the
/// scene, and set [texture] once flutter_scene is ready; nothing is drawn before.
///
/// ```dart
/// final snow = SceneSpriteWriter<Flake>(
///   columns: 4,
///   cell: (flake, pose) => flake.kind,
///   size: (flake) => 0.1,
/// );
/// scene.add(snow.node);
/// snow.texture = await Texture2D.fromImage(sheet);
/// await scene.warmUp(views, extraNodes: [snow.warmUpNode()]);
/// ```
///
/// Of a pose it takes
/// - `x`, `y` and `z`, in [node]'s units (y points up), counted from where [from] says;
/// - `rotate`, in degrees, which turns the picture as it faces the camera, anticlockwise as a
///   `SceneWriter` turns a node that faces it;
/// - `scale`, `scaleX` and `scaleY`, times [size];
/// - `opacity`.
///
/// Sprites that overlap are drawn in the order they were first written, not by how far off they
/// are. They take no light and cast no shadow.
final class SceneSpriteWriter<N extends Object> extends Writer<N>
    with ChangeNotifier {
  /// The node that shows every sprite, for the app to add to its scene.
  final Node node = Node(name: 'sprites');

  /// How many cells [texture] has across and down.
  final int columns, rows;

  /// Which cell shows a node at its pose, counted from 0 along each row, the top row first; the
  /// first when null. A picture that changes over time can read a key of its own from the pose.
  final int Function(N node, Pose pose)? cell;

  /// How wide and tall a node's cell is at a `scale` of 1, in [node]'s units; 1 when null.
  final double Function(N node)? size;

  /// Where a node's `x`, `y` and `z` count from, in [node]'s units; its middle when null. It is asked
  /// once, on the first flush that shows the node, so a node may start from wherever something else
  /// is by then. While the answer is null the node stays unseen, and it is asked again.
  final vm.Vector3? Function(N node)? from;

  final Map<N, _Sprite> _sprites = {};
  final Map<N, vm.Vector3?> _kept = {};
  final Expando<int> _cuts = Expando();
  TextureSource? _texture;
  SpriteMaterial? _material;
  BillboardGeometry? _batch;
  bool _dirty = false;
  bool _disposed = false;

  SceneSpriteWriter({
    this.columns = 1,
    this.rows = 1,
    this.cell,
    this.size,
    this.from,
  }) : assert(columns > 0 && rows > 0);

  @override
  bool get disposed => _disposed;

  /// The image the sprites are cells of; null, and nothing drawn, until the app sets it. Setting it
  /// needs flutter_scene to be ready.
  TextureSource? get texture => _texture;
  set texture(TextureSource? texture) {
    if (_disposed || identical(texture, _texture)) return;
    _texture = texture;
    if (texture == null) {
      node.mesh = null;
      _batch = null;
      _material = null;
    } else {
      (_material ??= SpriteMaterial()).colorTexture = texture;
    }
    redraw();
  }

  /// A node with one sprite, for the `extraNodes` of `Scene.warmUp`, which never shows them. A warm-up
  /// finds nothing to draw in [node] while no sprite shows, so without this the first sprite's frame
  /// waits for the sprites' pipeline to be built. The [texture] must be set.
  Node warmUpNode() {
    final material = _material;
    if (material == null) {
      throw StateError('gerak: warmUpNode before the texture is set');
    }
    final one = BillboardGeometry(capacity: 1)
      ..setInstance(0, center: vm.Vector3.zero(), width: 0.1, height: 0.1)
      ..commit(1);
    return Node(name: 'sprite to warm up', mesh: Mesh(one, material));
  }

  /// The nodes it holds, in the order they are drawn.
  List<N> get written => List.unmodifiable(_sprites.keys);

  /// How many writes of [node] were cuts.
  int cutsOf(N node) => _cuts[node] ?? 0;

  @override
  void write(N node, Pose pose) {
    if (_disposed) throw StateError('gerak: write after dispose');
    final sprite = _sprites[node];
    if (sprite != null) {
      if (mapEquals(sprite.pose, pose)) return;
      sprite.pose = Pose.of(pose);
    } else {
      _sprites[node] = _Sprite(Pose.of(pose))..from = _kept.remove(node);
    }
    _dirty = true;
  }

  @override
  void cut(N node) {
    if (_disposed) return;
    _cuts[node] = cutsOf(node) + 1;
  }

  /// With [keep], the node starts from the same place when it is written again.
  @override
  void detach(N node, {bool keep = false}) {
    if (_disposed) return;
    final sprite = _sprites.remove(node);
    if (!keep) {
      _kept.remove(node);
    } else if (sprite != null) {
      _kept[node] = sprite.from;
    }
    if (sprite != null) _dirty = true;
  }

  @override
  void flush() {
    if (_disposed || !_dirty) return;
    redraw();
  }

  /// Draws again now, as after the app changed what [cell] or [size] answers.
  void redraw() {
    if (_disposed) return;
    _dirty = false;
    final material = _material;
    if (material != null) {
      final batch = _batchFor(_sprites.length, material);
      batch.commit(fill(batch.instanceData));
    }
    notifyListeners();
  }

  /// The batch, with room for [count] sprites.
  BillboardGeometry _batchFor(int count, SpriteMaterial material) {
    final batch = _batch;
    if (batch != null && count <= batch.capacity) return batch;
    // Room to grow, so a crowd coming in one by one doesn't make a new batch each frame.
    final next = BillboardGeometry(capacity: math.max(32, count * 2))
      ..flipbookColumns = columns
      ..flipbookRows = rows;
    node.mesh = Mesh(next, material);
    return _batch = next;
  }

  /// Lays the sprites that show into [into], as [BillboardGeometry.instanceData] has them, and gives
  /// how many there are.
  @visibleForTesting
  int fill(Float32List into) {
    var count = 0;
    for (final MapEntry(key: node, value: sprite) in _sprites.entries) {
      final pose = sprite.pose;
      final opacity = finiteOr(pose['opacity'], 1).clamp(0.0, 1.0);
      if (opacity == 0) continue;
      final from = sprite.from ??= switch (this.from) {
        null => vm.Vector3.zero(),
        final from => from(node)?.clone(),
      };
      if (from == null) continue;
      final side = (size?.call(node) ?? 1) * finiteOr(pose['scale'], 1);
      final o = count * BillboardGeometry.floatsPerInstance;
      into
        ..[o] = from.x + finiteOr(pose['x'], 0)
        ..[o + 1] = from.y + finiteOr(pose['y'], 0)
        ..[o + 2] = from.z + finiteOr(pose['z'], 0)
        ..[o + 3] = side * finiteOr(pose['scaleX'], 1)
        ..[o + 4] = side * finiteOr(pose['scaleY'], 1)
        ..[o + 5] = finiteOr(pose['rotate'], 0) * math.pi / 180
        ..[o + 6] = 1
        ..[o + 7] = 1
        ..[o + 8] = 1
        ..[o + 9] = opacity
        ..[o + 10] = (cell?.call(node, pose) ?? 0).toDouble()
        ..fillRange(o + 11, o + 14, 0);
      count += 1;
    }
    return count;
  }

  /// Forgets every sprite and takes [node] out of the scene. The [texture] is the app's.
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _sprites.clear();
    _kept.clear();
    node
      ..mesh = null
      ..parent?.remove(node);
    _batch = null;
    _material = null;
    _texture = null;
    super.dispose();
  }
}
