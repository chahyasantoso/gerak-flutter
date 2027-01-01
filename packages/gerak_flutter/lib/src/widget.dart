import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;
import 'package:gerak/moves.dart' show ShiftParams, SpringOptions, shift;

import 'clock.dart' show holdMidFrameDraws;
import 'fade.dart';
import 'transform.dart';

part 'layout.dart';

/// What a [GerakNode] shows: placed, leaving during an exit run, kept out with its place saved,
/// or taken out for good.
enum NodeState {
  /// Shown onstage and interactive.
  placed,

  /// Still drawn onstage while its exit animation runs, but excluded from pointer input and
  /// semantics.
  leaving,

  /// Hidden offstage with its place kept so a later write can restore it.
  kept,

  /// Taken out for good after its element was removed.
  removed;

  /// Whether a node in this state stays onstage (drawn during placement or exit).
  bool get isShown => switch (this) {
    NodeState.placed || NodeState.leaving => true,
    NodeState.kept || NodeState.removed => false,
  };

  /// Whether a node in this state accepts pointer input and semantics focus.
  bool get isInteractive => switch (this) {
    NodeState.placed => true,
    NodeState.leaving || NodeState.kept || NodeState.removed => false,
  };
}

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
  ValueNotifier<Pose>? _numbers;

  GerakNode({this.name = '', this.onRemoved, this.rest = const {}})
    : _pose = rest,
      _transform = poseTransform(rest);

  /// The last pose written, finite numbers only, or [rest] while none was.
  Pose get pose => _pose;

  /// The keys of the [pose] that are no place, turn, scale or opacity (see [transformKeys]): what a
  /// painter or a builder shows. It tells its listeners only when one of them has changed, so not
  /// while the node just moves or fades. `Painted` paints with it.
  ValueListenable<Pose> get numbers =>
      _numbers ??= ValueNotifier(numbersOf(_pose));

  /// The number written for [key], or the one that changes nothing while there is none: 1 for a
  /// scale and the opacity, else 0.
  double read(String key) => _pose[key] ?? identity(key);

  /// The pose's transform, or null when it has no transform keys.
  Matrix4? get transform => _transform;

  /// The written opacity clamped to 0..1, or 1 when none was written.
  double get opacity => (_pose['opacity'] ?? 1).clamp(0, 1).toDouble();

  /// Whether the node is placed, leaving, kept after its element was removed, or removed.
  NodeState get state => _state;

  /// How many writes were cuts: jumps on purpose rather than steps of the motion.
  int get cuts => _cuts;

  /// How many times the engine wrote the node's pose: 0 while no element moves it.
  int get writes => _writes;

  void _write(Pose given) {
    if (_writes > 0 && _state.isShown && _samePose(_pose, given)) {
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
    _tellNumbers();
    _writes += 1;
    _state = _state == NodeState.leaving ? NodeState.leaving : NodeState.placed;
    notifyListeners();
  }

  void _tellNumbers() {
    final numbers = _numbers;
    if (numbers == null) return;
    final now = numbersOf(_pose);
    if (!_samePose(numbers.value, now)) numbers.value = now;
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

  void _leave() {
    if (_state != NodeState.placed) return;
    _state = NodeState.leaving;
    notifyListeners();
  }

  void _keep() {
    if (!_state.isShown) return;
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
  void dispose() {
    _numbers?.dispose();
    super.dispose();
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
  void leaving(GerakNode node) {
    if (_disposed) return;
    node._leave();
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

  /// When true, isolates both this node and its child in repaint boundaries: an outer boundary
  /// keeps changes to this node's pose (transform, opacity, or [builder]) from dirtying the
  /// enclosing parent boundary (such as a sheet, shadow, viewport, or route), and an inner
  /// [RepaintBoundary] caches [child] so frames that only move this node reuse its last picture
  /// instead of painting it again.
  final bool repaintBoundary;

  /// When true, fades through a [FadeScope] instead of a layer: the child reads
  /// `FadeScope.of(context)`, [node.opacity] times any scope above, and fades its own colours by it
  /// (see [fadeColour] and [fadeTextStyle]). The child is painted whole or, at 0, not at all, so no
  /// fade costs an offscreen `saveLayer`. Where its parts overlap, they show through each other
  /// as they fade, which a layer would hide.
  final bool fadeScope;

  /// Whether this draws a copy of a node another [Moved] shows (see [Moved.mirror]).
  final bool mirror;

  /// Opacity threshold below which pointer hit-testing and semantics are suppressed, even while
  /// the node stays onstage. Set to `0` to keep faded nodes interactive. Defaults to `0.05`.
  final double hiddenBelow;

  /// Shows [child] (or [builder]) at [node]'s pose, suppressing pointer input and semantics while
  /// [node] is leaving or its opacity is below [hiddenBelow].
  const Moved({
    super.key,
    required this.node,
    this.alignment = Alignment.center,
    this.selfFade = false,
    this.fadeScope = false,
    this.repaintBoundary = false,
    this.hiddenBelow = 0.05,
    this.child,
    this.builder,
  }) : assert(hiddenBelow >= 0 && hiddenBelow <= 1),
       mirror = false;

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
    this.hiddenBelow = 0.05,
    this.child,
    this.builder,
  }) : assert(hiddenBelow >= 0 && hiddenBelow <= 1),
       mirror = true;

  @override
  Widget build(BuildContext context) =>
      mirror ? _build() : _LayoutProbe(node: node, child: _build());

  static final Matrix4 _identity = Matrix4.identity();

  Widget _build() {
    final shown = repaintBoundary && child != null && child is! RepaintBoundary
        ? RepaintBoundary(child: child)
        : child;
    final content = builder != null || fadeScope
        ? _rebuilt(shown)
        : _direct(shown);
    return repaintBoundary ? _PoseBoundary(child: content) : content;
  }

  Widget _direct(Widget? shown) {
    // The node's pose goes straight to the render objects, which listen to it: a pose repaints
    // the node and builds nothing. Same shape as the rebuilt path below.
    final offstage = _PoseOffstage(
      node: node,
      child: shown ?? const SizedBox.shrink(),
    );
    final gated = _PoseInteraction(
      node: node,
      hiddenBelow: hiddenBelow,
      child: offstage,
    );
    return _PoseTransform(
      node: node,
      alignment: alignment,
      child: selfFade ? gated : _PoseOpacity(node: node, child: gated),
    );
  }

  Widget _rebuilt(Widget? child) => ListenableBuilder(
    listenable: node,
    child: child,
    builder: (context, child) {
      Widget shown = _PoseInteraction(
        node: node,
        hiddenBelow: hiddenBelow,
        child: Offstage(
          offstage: !node.state.isShown,
          child: builder == null
              ? (child ?? const SizedBox.shrink())
              : builder!(context, node.pose, child),
        ),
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

/// Whether [render] is the interaction gate a [Moved] uses to suppress hit-testing and semantics
/// when faded or leaving. For the scene check. Not exported.
bool isMovedInteraction(RenderObject render) =>
    render is _RenderPoseInteraction;

/// Whether [render] is the outer repaint boundary a [Moved] uses when `repaintBoundary` is true.
/// For the scene check. Not exported.
bool isMovedBoundary(RenderObject render) => render is _RenderPoseBoundary;

/// An outer repaint boundary for [Moved] that skips its own layout bounds during hit-testing,
/// so a node translated outside its laid-out box remains interactive.
final class _PoseBoundary extends SingleChildRenderObjectWidget {
  const _PoseBoundary({super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPoseBoundary();
}

final class _RenderPoseBoundary extends RenderProxyBox {
  @override
  bool get isRepaintBoundary => true;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!hitTestChildren(result, position: position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}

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
  RenderObject createRenderObject(BuildContext context) => _RenderPoseTransform(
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

/// Gates pointer hit-testing and semantics on its node's state and opacity without rebuilding.
final class _PoseInteraction extends SingleChildRenderObjectWidget {
  final GerakNode node;
  final double hiddenBelow;

  const _PoseInteraction({
    required this.node,
    required this.hiddenBelow,
    super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPoseInteraction(node, hiddenBelow: hiddenBelow);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPoseInteraction renderObject,
  ) {
    renderObject
      ..node = node
      ..hiddenBelow = hiddenBelow;
  }
}

final class _RenderPoseInteraction extends RenderProxyBox {
  GerakNode _node;
  double _hiddenBelow;
  bool _wasHidden;

  _RenderPoseInteraction(this._node, {required double hiddenBelow})
    : _hiddenBelow = hiddenBelow,
      _wasHidden = !_node.state.isInteractive || _node.opacity < hiddenBelow;

  bool get _hidden =>
      !_node.state.isInteractive || _node.opacity < _hiddenBelow;

  set node(GerakNode value) {
    if (identical(value, _node)) return;
    if (attached) _node.removeListener(_update);
    _node = value;
    if (attached) _node.addListener(_update);
    _update();
  }

  set hiddenBelow(double value) {
    if (value == _hiddenBelow) return;
    _hiddenBelow = value;
    _update();
  }

  void _update() {
    final hidden = _hidden;
    if (hidden == _wasHidden) return;
    _wasHidden = hidden;
    markNeedsSemanticsUpdate();
  }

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

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_hidden) return false;
    return super.hitTest(result, position: position);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    if (_hidden) return;
    super.visitChildrenForSemantics(visitor);
  }
}

/// An [Offstage] that follows its node's state itself: offstage unless shown.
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

  _RenderPoseOffstage(this._node) : super(offstage: !_node.state.isShown);

  set node(GerakNode value) {
    if (identical(value, _node)) return;
    if (attached) _node.removeListener(_update);
    _node = value;
    if (attached) _node.addListener(_update);
    _update();
  }

  void _update() => offstage = !_node.state.isShown;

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
