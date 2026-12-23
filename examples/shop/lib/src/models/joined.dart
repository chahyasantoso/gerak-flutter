import 'package:flutter_scene/scene.dart';
import 'package:gerak/gerak.dart' show Pose, Writer;
import 'package:vector_math/vector_math.dart' as vm;

/// A model's pieces drawn as one while none of them has moved from its place in the model.
///
/// Each piece a 3D view draws costs the frame time of its own, whatever its size, and a toy waiting
/// at the side of the shelf, or a present under it, seldom moves within itself. So the pieces that
/// share a material are copied into one mesh. It shows while they all stand where the model has
/// them, and the pieces themselves show as soon as one moves.
///
/// Make it before any motion writes the pieces, and once their nodes have their last parents.
final class JoinedPieces {
  // The pieces, and the one mesh per material that stands in for them.
  final List<Node> _pieces;
  final List<Node> _joined = [];

  // Every node between the model's root and a piece, with its transform in the model at rest.
  final Map<Node, vm.Matrix4> _rest;

  bool _still = false;

  JoinedPieces._(this._pieces, this._rest);

  /// Joins the pieces under [root], or returns null when no two of them can be joined. Pieces of a
  /// see-through material stay apart, as they are drawn in order of depth.
  static JoinedPieces? of(Node root) {
    final byMaterial = Map<Material, List<(Node, Geometry)>>.identity();
    final paths = Map<Node, List<Node>>.identity();
    void visit(Node node, List<Node> path) {
      final primitives = node.mesh?.primitives;
      // Only a node that draws and does nothing else: hiding it must hide no other.
      if (primitives != null &&
          primitives.length == 1 &&
          node.children.isEmpty) {
        final MeshPrimitive(:geometry, :material) = primitives.first;
        if (_opaque(material) && geometry.isReadable) {
          (byMaterial[material] ??= []).add((node, geometry));
          paths[node] = path;
        }
      }
      for (final child in node.children) {
        visit(child, [...path, child]);
      }
    }

    visit(root, const []);
    byMaterial.removeWhere((_, pieces) => pieces.length < 2);
    if (byMaterial.isEmpty) return null;

    final rest = Map<Node, vm.Matrix4>.identity();
    final result = JoinedPieces._([
      for (final pieces in byMaterial.values)
        for (final (node, _) in pieces) node,
    ], rest);
    for (final MapEntry(key: material, value: pieces) in byMaterial.entries) {
      final meshes = <MeshData>[];
      for (final (node, geometry) in pieces) {
        final within = vm.Matrix4.identity();
        for (final step in paths[node]!) {
          rest[step] ??= step.localTransform.clone();
          within.multiply(step.localTransform);
        }
        meshes.add(geometry.extractMeshData().transformed(within));
      }
      final joined = Node(
        name: 'joined ${root.name}',
        mesh: Mesh(MeshGeometry.fromMeshData(MeshData.merge(meshes)), material),
      )..visible = false;
      result._joined.add(joined);
      root.add(joined);
    }
    return result..update();
  }

  static bool _opaque(Material material) =>
      material is PhysicallyBasedMaterial &&
      material.alphaMode == AlphaMode.opaque;

  /// Whether the pieces show as one now.
  bool get still => _still;

  /// Whether [node]'s pose tells where a piece stands.
  bool watches(Node node) => _rest.containsKey(node);

  /// Shows the pieces as one, or apart, as they stand now.
  void update() {
    final still = _rest.entries.every(_inPlace);
    if (still == _still) return;
    _still = still;
    for (final node in _joined) {
      node.visible = still;
    }
    for (final node in _pieces) {
      node.visible = !still;
    }
  }

  bool _inPlace(MapEntry<Node, vm.Matrix4> entry) {
    final MapEntry(key: node, value: rest) = entry;
    // The pieces' own `visible` is this class's; a node above them that is hidden hides its piece.
    if (!node.visible && !_pieces.contains(node)) return false;
    final now = node.localTransform.storage;
    final then = rest.storage;
    for (var i = 0; i < 16; i++) {
      // Less than a tenth of a pixel on the shelf.
      if ((now[i] - then[i]).abs() > 1e-4) return false;
    }
    return true;
  }
}

/// A second writer for the scene's nodes, beside its `SceneWriter`: once the poses of a frame are
/// written, it shows the pieces of each of its [JoinedPieces] as one or apart. A model that nothing
/// writes costs nothing.
final class JoinWriter extends Writer<Node> {
  final List<JoinedPieces> _all = [];
  final Set<JoinedPieces> _written = {};

  /// Watches [pieces] from now on; null is left out.
  void add(JoinedPieces? pieces) {
    if (pieces != null) _all.add(pieces);
  }

  @override
  void write(Node node, Pose pose) => _touch(node);

  @override
  void detach(Node node, {bool keep = false}) => _touch(node);

  void _touch(Node node) {
    for (final pieces in _all) {
      if (pieces.watches(node)) _written.add(pieces);
    }
  }

  @override
  void flush() {
    for (final pieces in _written) {
      pieces.update();
    }
    _written.clear();
  }
}
