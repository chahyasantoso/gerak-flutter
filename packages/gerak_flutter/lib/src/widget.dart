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

  /// When true, the child paints into a layer of its own ([RepaintBoundary]), so a frame that
  /// only moves the node re-uses the child's last picture instead of painting it again. A visible
  /// node's opacity layer already does that, so this matters with [selfFade], [fadeScope] or a
  /// [builder], for a child that is costly to paint.
  final bool repaintBoundary;

  /// When true, fades through a [FadeScope] instead of a layer: the child reads
  /// `FadeScope.of(context)`, [node.opacity] times any scope above, and fades its own colours by it
  /// (see [fadeColour] and [fadeTextStyle]). The child is painted whole or, at 0, not at all, so no
  /// fade costs an offscreen `saveLayer`. Where its parts overlap, they show through each other
  /// as they fade, which a layer would hide.
  final bool fadeScope;

  /// Whether this draws a copy of a node another [Moved] shows (see [Moved.mirror]).
  final bool mirror;

  const Moved({
    super.key,
    required this.node,
    this.alignment = Alignment.center,
    this.selfFade = false,
    this.fadeScope = false,
    this.repaintBoundary = false,
    this.child,
    this.builder,
  }) : mirror = false;

  /// Shows [child] at the pose of [node], a node another [Moved] already shows, without owning
  /// it: a reflection, a thumbnail, or a small plate that spins as the big one does, all from one
  /// element. Its place is not the node's: [place] still reads the other [Moved]'s box, and the
  /// scene check follows the node there and skips the copy.
  const Moved.mirror({
    super.key,
    required this.node,
    this.alignment = Alignment.center,
    this.selfFade = false,
    this.fadeScope = false,
    this.repaintBoundary = false,
    this.child,
    this.builder,
  }) : mirror = true;

  @override
  Widget build(BuildContext context) =>
      mirror ? _build() : _LayoutProbe(node: node, child: _build());

  static final Matrix4 _identity = Matrix4.identity();

  Widget _build() {
    final shown = repaintBoundary && child != null
        ? RepaintBoundary(child: child)
        : child;
    if (builder != null || fadeScope) return _rebuilt(shown);
    // The node's pose goes straight to the render objects, which listen to it: a pose repaints
    // the node and builds nothing. Same shape as the rebuilt path below.
    final offstage = _PoseOffstage(
      node: node,
      child: shown ?? const SizedBox.shrink(),
    );
    return _PoseTransform(
      node: node,
      alignment: alignment,
      child: selfFade ? offstage : _PoseOpacity(node: node, child: offstage),
    );
  }

  Widget _rebuilt(Widget? child) => ListenableBuilder(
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

/// Whether [widget] is the `Offstage` a [Moved] hides its child with, the innermost of its
/// wrappers: an [Offstage] when its pose is built, or the one that listens to its node. For the
/// scene check. Not exported.
bool isMovedOffstage(Widget widget) =>
    widget is Offstage || widget is _PoseOffstage;

/// A [Transform] that reads its node's pose itself, so a pose costs a repaint, not a build.
final class _PoseTransform extends SingleChildRenderObjectWidget {
  final GerakNode node;
  final AlignmentGeometry alignment;
  const _PoseTransform({
    required this.node,
    required this.alignment,
    super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPoseTransform(
        node,
        alignment: alignment,
        textDirection: Directionality.maybeOf(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPoseTransform renderObject,
  ) {
    renderObject
      ..node = node
      ..alignment = alignment
      ..textDirection = Directionality.maybeOf(context);
  }
}

final class _RenderPoseTransform extends RenderTransform {
  GerakNode _node;

  _RenderPoseTransform(this._node, {super.alignment, super.textDirection})
    : super(transform: _node.transform ?? Moved._identity);

  set node(GerakNode value) {
    if (identical(value, _node)) return;
    if (attached) _node.removeListener(_update);
    _node = value;
    if (attached) _node.addListener(_update);
    _update();
  }

  void _update() => transform = _node.transform ?? Moved._identity;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _node.addListener(_update);
    _update();
  }

  @override
  void detach() {
    _node.removeListener(_update);
    super.detach();
  }
}

/// An [Opacity] that reads its node's opacity itself.
final class _PoseOpacity extends SingleChildRenderObjectWidget {
  final GerakNode node;
  const _PoseOpacity({required this.node, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPoseOpacity(node);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPoseOpacity renderObject,
  ) => renderObject.node = node;
}

final class _RenderPoseOpacity extends RenderOpacity {
  GerakNode _node;

  _RenderPoseOpacity(this._node) : super(opacity: _node.opacity);

  set node(GerakNode value) {
    if (identical(value, _node)) return;
    if (attached) _node.removeListener(_update);
    _node = value;
    if (attached) _node.addListener(_update);
    _update();
  }

  void _update() => opacity = _node.opacity;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _node.addListener(_update);
    _update();
  }

  @override
  void detach() {
    _node.removeListener(_update);
    super.detach();
  }
}

/// An [Offstage] that follows its node's state itself: offstage unless placed.
final class _PoseOffstage extends SingleChildRenderObjectWidget {
  final GerakNode node;
  const _PoseOffstage({required this.node, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPoseOffstage(node);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPoseOffstage renderObject,
  ) => renderObject.node = node;
}

final class _RenderPoseOffstage extends RenderOffstage {
  GerakNode _node;

  _RenderPoseOffstage(this._node)
    : super(offstage: _node.state != NodeState.placed);

  set node(GerakNode value) {
    if (identical(value, _node)) return;
    if (attached) _node.removeListener(_update);
    _node = value;
    if (attached) _node.addListener(_update);
    _update();
  }

  void _update() => offstage = _node.state != NodeState.placed;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _node.addListener(_update);
    _update();
  }

  @override
  void detach() {
    _node.removeListener(_update);
    super.detach();
  }
}
