import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;
import 'package:gerak/moves.dart' show ShiftParams, shift;

import 'clock.dart' show holdMidFrameDraws;
import 'fade.dart';
import 'transform.dart';

part 'layout.dart';

/// What a [GerakNode] shows: placed, kept out with its place saved, or taken out for good.
enum NodeState { placed, kept, removed }

/// A node the engine moves; a [Moved] widget shows its pose. Give it to `engine.element`.
class GerakNode extends ChangeNotifier {
  /// A name for messages and tools.
  final String name;

  /// Runs once when the engine takes the node out for good, as after `remove`'s exit, so the app
  /// can drop its widget.
  final void Function(GerakNode node)? onRemoved;

  /// The pose a [Moved] draws until the engine first writes the node, such as
  /// `{'opacity': 0}` for a layer that must stay unseen until its element starts it. Empty by
  /// default, which draws the child as it is: opaque and in place.
  final Pose rest;

  Pose _pose;
  Matrix4? _transform;
  NodeState _state = NodeState.placed;
  int _cuts = 0;
  int _writes = 0;
  _RenderLayoutProbe? _probe;
  _RelayoutBatch? _batch;

  GerakNode({this.name = '', this.onRemoved, this.rest = const {}})
    : _pose = rest,
      _transform = poseTransform(rest);

  /// The last pose written, finite numbers only, or [rest] while none was.
  Pose get pose => _pose;

  /// The pose's transform, or null when it has no transform keys.
  Matrix4? get transform => _transform;

  /// The written opacity clamped to 0..1, or 1 when none was written.
  double get opacity => (_pose['opacity'] ?? 1).clamp(0, 1).toDouble();

  /// Whether the node is placed, kept after its element was removed, or removed.
  NodeState get state => _state;

  /// How many writes were cuts: jumps on purpose rather than steps of the motion.
  int get cuts => _cuts;

  /// How many times the engine wrote the node's pose: 0 while no element moves it.
  int get writes => _writes;

  void _write(Pose given) {
    if (_writes > 0 && _state == NodeState.placed && _samePose(_pose, given)) {
      return;
    }
    var allFinite = true;
    for (final value in given.values) {
      if (!value.isFinite) {
        allFinite = false;
        break;
      }
    }
    _pose = allFinite
        ? Map.of(given)
        : {
            for (final MapEntry(:key, :value) in given.entries)
              if (value.isFinite) key: value,
          };
    _transform = poseTransform(_pose);
    _writes += 1;
    _state = NodeState.placed;
    notifyListeners();
  }

  static bool _samePose(Pose a, Pose b) {
    if (a.length != b.length) return false;
    for (final MapEntry(:key, :value) in b.entries) {
      if (!value.isFinite) return false;
      final prev = a[key];
      if (prev == null || prev != value) return false;
    }
    return true;
  }

  void _keep() {
    if (_state != NodeState.placed) return;
    _state = NodeState.kept;
    notifyListeners();
  }

  void _remove() {
    if (_state == NodeState.removed) return;
    _state = NodeState.removed;
    notifyListeners();
    onRemoved?.call(this);
  }

  @override
  String toString() => 'GerakNode($name)';
}

/// A writer for [GerakNode]s: each write sets the node's pose, and its [Moved] widgets rebuild.
final class WidgetWriter extends Writer<GerakNode> {
  bool _disposed = false;

  @override
  bool get disposed => _disposed;

  @override
  void write(GerakNode node, Pose pose) {
    if (_disposed) throw StateError('gerak: write after dispose');
    node._write(pose);
  }

  @override
  void cut(GerakNode node) {
    if (_disposed) return;
    node._cuts += 1;
  }

  @override
  void detach(GerakNode node, {bool keep = false}) {
    if (_disposed) return;
    if (keep) {
      node._keep();
    } else {
      node._remove();
    }
  }

  @override
  void dispose() {
    _disposed = true;
  }
}

/// Shows [child] at [node]'s pose: its transform about [alignment], its opacity, and offstage while
/// the node is out. A tap reaches it where it is drawn as long as its ancestors' boxes hold that
/// point. [builder] gets the whole pose, for keys of the app's own such as a colour.
class Moved extends StatelessWidget {
  /// The node whose pose this widget shows.
  final GerakNode node;

  /// The origin of turns and scales, as in [Transform]: the centre by default.
  final AlignmentGeometry alignment;

  /// The widget that moves.
  final Widget? child;
  final Widget Function(BuildContext context, Pose pose, Widget? child)?
  /// Builds from the pose each frame, for a look the transform and opacity can't give, such as a
  /// colour.
  builder;

  /// When true, skips wrapping [child] in an [Opacity] layer and lets [builder] or [child] apply
  /// [node.opacity] directly, avoiding an offscreen `saveLayer` on full-screen surfaces.
  final bool selfFade;

  /// When true, fades through a [FadeScope] instead of a layer: the child reads
  /// `FadeScope.of(context)`, [node.opacity] times any scope above, and fades its own colours by it
  /// (see [fadeColour] and [fadeTextStyle]). The child is painted whole or, at 0, not at all, so no
  /// fade costs an offscreen `saveLayer`. Where its parts overlap, they show through each other
  /// as they fade, which a layer would hide.
  final bool fadeScope;

  const Moved({
    super.key,
    required this.node,
    this.alignment = Alignment.center,
    this.selfFade = false,
    this.fadeScope = false,
    this.child,
    this.builder,
  });

  @override
  Widget build(BuildContext context) =>
      _LayoutProbe(node: node, child: _build());

  static final Matrix4 _identity = Matrix4.identity();

  Widget _build() => ListenableBuilder(
    listenable: node,
    child: child,
    builder: (context, child) {
      Widget shown = Offstage(
        offstage: node.state != NodeState.placed,
        child: builder == null
            ? (child ?? const SizedBox.shrink())
            : builder!(context, node.pose, child),
      );
      if (fadeScope) {
        final opacity = node.opacity;
        // An opacity layer at 1 needs no offscreen pass; at 0 it skips painting. Either way the
        // tree keeps its shape, so a child's state lives through a fade to nothing.
        shown = Opacity(
          opacity: opacity <= 0 ? 0 : 1,
          child: FadeScope(
            opacity: FadeScope.of(context) * opacity,
            child: shown,
          ),
        );
      } else if (!selfFade) {
        shown = Opacity(opacity: node.opacity, child: shown);
      }
      // Outermost, so a tap is tested where the node is drawn: a transform skips its own bounds.
      // Keep the wrapper tree shape invariant across poses so stateful children never unmount.
      return Transform(
        transform: node.transform ?? _identity,
        alignment: alignment,
        child: shown,
      );
    },
  );
}
