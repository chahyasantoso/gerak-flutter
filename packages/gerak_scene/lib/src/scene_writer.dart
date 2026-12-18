import 'package:flutter/foundation.dart';
import 'package:flutter_scene/scene.dart';
import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart' show quaternionFromEuler3dAngles;
import 'package:vector_math/vector_math.dart' as vm;

/// Writes one custom pose key's finite value onto a node, such as a morph weight or a light's
/// intensity.
typedef ScenePropertyWriter = void Function(Node node, double value);

double _finiteOr(double? value, double fallback) =>
    value != null && value.isFinite ? value : fallback;

bool _samePose(Pose a, Pose b) {
  if (a.length != b.length) return false;
  for (final MapEntry(:key, :value) in b.entries) {
    final prev = a[key];
    if (prev == null || prev != value) return false;
  }
  return true;
}

/// The alpha a material had before the writer faded it, and its alpha mode.
final class _Faded {
  final Material material;
  final double alpha;
  final AlphaMode mode;
  _Faded(this.material, this.alpha, this.mode);
}

AlphaMode? _alphaModeOf(Material material) => switch (material) {
  PhysicallyBasedMaterial m => m.alphaMode,
  UnlitMaterial m => m.alphaMode,
  _ => null,
};

vm.Vector4? _colorOf(Material material) => switch (material) {
  PhysicallyBasedMaterial m => m.baseColorFactor,
  UnlitMaterial m => m.baseColorFactor,
  _ => null,
};

void _setAlpha(Material material, double alpha, AlphaMode mode) {
  final color = _colorOf(material);
  if (color == null) return;
  final next = vm.Vector4(color.r, color.g, color.b, alpha);
  switch (material) {
    case final PhysicallyBasedMaterial m:
      m.baseColorFactor = next;
      if (m.alphaMode != mode) m.alphaMode = mode;
    case final UnlitMaterial m:
      m.baseColorFactor = next;
      if (m.alphaMode != mode) m.alphaMode = mode;
    default:
  }
}

final class _Custom {
  final double first;
  double last;
  bool carried;
  _Custom(this.first, this.last, this.carried);
}

final class _NodeState {
  final vm.Vector3 position;
  final vm.Quaternion rotation;
  final vm.Vector3 scale;
  final Map<Material, _Faded> faded = {};
  final Map<String, _Custom> customs = {};
  final int order;
  Pose pose = {};
  double lastX = 0;
  double lastY = 0;
  double lastZ = 0;
  double lastRx = 0;
  double lastRy = 0;
  double lastRz = 0;
  double lastSx = 1;
  double lastSy = 1;
  double lastSz = 1;
  double opacity = 1;
  // Hidden by an opacity of 0, and by a `visible` of 0 or less.
  bool hidden = false;
  bool off = false;
  // The node's own visibility from before the writer hid it, while it is hidden.
  bool? found;

  _NodeState(Node node, this.order)
    : position = node.position,
      rotation = node.rotation,
      scale = node.scale;
}

/// A writer for flutter_scene [Node]s, the 3D twin of the widget writer.
///
/// The first write of a node captures its transform as rest. Each write then sets
/// - position to rest plus `x`, `y` and `z`, in scene units (y points up, as in glTF);
/// - rotation to rest turned by `rotate` (about z), `rotateX` and `rotateY`, in degrees, in Z-X-Y
///   order, the same order as gerak's three.js writer and `turnBetween`;
/// - scale to rest times `scale`, `scaleX`, `scaleY` and `scaleZ`;
/// - opacity onto the base colour alpha of the node's own physically based and unlit materials, down
///   to nodes the writer moves itself. Opacity 0 hides the node. The materials change in place,
///   so a material shared with a node that should not fade needs a copy.
/// - `visible`: the node is hidden while it is 0 or less and shown above 0, its materials untouched.
///   For something out of sight, such as a model sunk inside another: it stops drawing, where
///   opacity would turn its materials to blending first. It multiplies in an `add` lane and is 1
///   where no pose gives it, so a move can carry it from 1 to 0 with the rest of the pose.
///
/// A node the writer hid shows again, as the app last had it, when neither hides it any more.
///
/// [custom] writes other pose keys. Detach takes the node out of its parent; with `keep` a
/// placeholder holds its place until the next write puts it back.
final class SceneWriter extends Writer<Node> with ChangeNotifier {
  /// Writers for pose keys other than the transform and opacity, by key.
  final Map<String, ScenePropertyWriter> custom;
  final Map<Node, _NodeState> _states = {};
  final Map<Node, Node> _places = {};
  final Expando<int> _cuts = Expando();
  int _writes = 0;
  bool _dirty = false;
  bool _disposed = false;

  @override
  bool get disposed => _disposed;

  /// A writer for flutter_scene nodes; [custom] maps a pose key to how it writes that key on a node.
  SceneWriter({this.custom = const {}});

  /// How many writes of [node] were cuts.
  int cutsOf(Node node) => _cuts[node] ?? 0;

  /// The last pose written to [node], or null when the writer does not hold it.
  Pose? poseOf(Node node) {
    final state = _states[node];
    return state == null ? null : Map.unmodifiable(state.pose);
  }

  /// The opacity the writer last gave [node], 1 when no pose faded it.
  double opacityOf(Node node) => _states[node]?.opacity ?? 1;

  /// The nodes the writer holds, in first-write order.
  List<Node> get written {
    final entries = _states.entries.toList()
      ..sort((a, b) => a.value.order.compareTo(b.value.order));
    return [for (final entry in entries) entry.key];
  }

  /// The node's name with its first-write number, as the scene check names a moved element.
  String? labelOf(Node node) {
    final state = _states[node];
    if (state == null) return null;
    final name = node.name.isEmpty ? 'node' : node.name;
    return '$name#${state.order}';
  }

  @override
  void write(Node node, Pose pose) {
    if (_disposed) throw StateError('gerak: write after dispose');
    final placeholder = _places.remove(node);
    if (placeholder != null) {
      final parent = placeholder.parent;
      if (parent != null) {
        final index = parent.children.indexOf(placeholder);
        parent.remove(placeholder);
        _insertAt(parent, node, index);
      }
    }

    final existing = _states[node];
    if (placeholder == null &&
        existing != null &&
        _samePose(existing.pose, pose)) {
      return;
    }
    final state = existing ?? (_states[node] = _NodeState(node, ++_writes));
    state.pose = Pose.of(pose);

    final x = _finiteOr(pose['x'], 0);
    final y = _finiteOr(pose['y'], 0);
    final z = _finiteOr(pose['z'], 0);
    if (x != state.lastX || y != state.lastY || z != state.lastZ) {
      state
        ..lastX = x
        ..lastY = y
        ..lastZ = z;
      node.position = state.position.clone()
        ..x += x
        ..y += y
        ..z += z;
    }

    final rx = _finiteOr(pose['rotateX'], 0);
    final ry = _finiteOr(pose['rotateY'], 0);
    final rz = _finiteOr(pose['rotate'], 0);
    if (rx != state.lastRx || ry != state.lastRy || rz != state.lastRz) {
      state
        ..lastRx = rx
        ..lastRy = ry
        ..lastRz = rz;
      if (rx == 0 && ry == 0 && rz == 0) {
        node.rotation = state.rotation.clone();
      } else {
        final q = quaternionFromEuler3dAngles(
          rotate: rz,
          rotateX: rx,
          rotateY: ry,
        );
        node.rotation = state.rotation * vm.Quaternion(q.x, q.y, q.z, q.w);
      }
    }

    final s = _finiteOr(pose['scale'], 1);
    final sx = s * _finiteOr(pose['scaleX'], 1);
    final sy = s * _finiteOr(pose['scaleY'], 1);
    final sz = s * _finiteOr(pose['scaleZ'], 1);
    if (sx != state.lastSx || sy != state.lastSy || sz != state.lastSz) {
      state
        ..lastSx = sx
        ..lastSy = sy
        ..lastSz = sz;
      node.scale = vm.Vector3(
        state.scale.x * sx,
        state.scale.y * sy,
        state.scale.z * sz,
      );
    }

    _writeOpacity(node, state, pose['opacity']);
    if (!custom.containsKey('visible')) {
      final visible = pose['visible'];
      state.off = visible != null && visible.isFinite && visible <= 0;
    }
    _syncVisible(node, state);
    _writeCustoms(node, state);
    _dirty = true;
  }

  void _writeOpacity(Node node, _NodeState state, double? opacity) {
    if (opacity != null && opacity.isFinite) {
      final u = opacity.clamp(0.0, 1.0);
      if (u == 1) {
        state.opacity = 1;
        if (state.faded.isNotEmpty) _restoreMaterials(state);
        state.hidden = false;
        return;
      }
      if (u == state.opacity) return;
      state.opacity = u;
      for (final material in _ownMaterials(node)) {
        final found = state.faded[material] ??= _Faded(
          material,
          _colorOf(material)!.a,
          _alphaModeOf(material)!,
        );
        _setAlpha(material, found.alpha * u, AlphaMode.blend);
      }
      state.hidden = u == 0;
    } else {
      state.opacity = 1;
      if (state.faded.isNotEmpty) _restoreMaterials(state);
      state.hidden = false;
    }
  }

  void _writeCustoms(Node node, _NodeState state) {
    custom.forEach((name, write) {
      final value = state.pose[name];
      final record = state.customs[name];
      if (value == null) {
        if (record != null && record.carried) {
          write(node, record.first);
          record
            ..carried = false
            ..last = record.first;
        }
      } else if (value.isFinite) {
        if (record == null) {
          write(node, value);
          state.customs[name] = _Custom(value, value, true);
        } else {
          if (record.last != value) write(node, value);
          record
            ..carried = true
            ..last = value;
        }
      }
    });
  }

  /// The faded-capable materials of [root] and of descendants the writer does not move itself.
  Iterable<Material> _ownMaterials(Node root) sync* {
    final seen = <Material>{};
    final stack = <Node>[root];
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      if (!identical(node, root) && _states.containsKey(node)) continue;
      for (final primitive
          in node.mesh?.primitives ?? const <MeshPrimitive>[]) {
        final material = primitive.material;
        if (_colorOf(material) != null && seen.add(material)) yield material;
      }
      stack.addAll(node.children);
    }
  }

  void _restoreMaterials(_NodeState state) {
    for (final found in state.faded.values) {
      _setAlpha(found.material, found.alpha, found.mode);
    }
    state.faded.clear();
  }

  // Hides the node while an opacity of 0 or a `visible` of 0 hides it, and gives it back its own
  // visibility once neither does.
  void _syncVisible(Node node, _NodeState state) {
    if (state.hidden || state.off) {
      state.found ??= node.visible;
      if (node.visible) node.visible = false;
    } else if (state.found case final found?) {
      state.found = null;
      if (node.visible != found) node.visible = found;
    }
  }

  void _showAgain(Node node, _NodeState state) {
    state
      ..hidden = false
      ..off = false;
    _syncVisible(node, state);
  }

  void _insertAt(Node parent, Node child, int index) {
    parent.add(child);
    final end = parent.children.length - 1;
    if (index >= 0 && index < end) {
      parent.children
        ..removeAt(end)
        ..insert(index, child);
    }
  }

  @override
  void cut(Node node) {
    if (_disposed) return;
    _cuts[node] = cutsOf(node) + 1;
  }

  @override
  void detach(Node node, {bool keep = false}) {
    if (_disposed) return;
    if (keep) {
      if (_places.containsKey(node)) return;
      final parent = node.parent;
      if (parent != null) {
        final index = parent.children.indexOf(node);
        parent.remove(node);
        final placeholder = Node(name: '${node.name} (kept place)');
        _insertAt(parent, placeholder, index);
        _places[node] = placeholder;
      }
      _dirty = true;
      return;
    }
    final placeholder = _places.remove(node);
    placeholder?.parent?.remove(placeholder);
    final state = _states.remove(node);
    if (state != null) {
      _restoreMaterials(state);
      _showAgain(node, state);
    }
    node.parent?.remove(node);
    _dirty = true;
  }

  @override
  void flush() {
    if (_disposed || !_dirty) return;
    _dirty = false;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final MapEntry(key: node, value: placeholder) in _places.entries) {
      placeholder.parent?.remove(placeholder);
      final state = _states.remove(node);
      if (state != null) {
        _restoreMaterials(state);
        _showAgain(node, state);
      }
    }
    _places.clear();
    _states.clear();
    super.dispose();
  }
}
