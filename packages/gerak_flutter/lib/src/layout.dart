part of 'widget.dart';

/// The lane [relayout] runs `shift` on unless told otherwise; an `add` lane when new.
const relayoutLane = 'layout';

/// The centre of [node]'s layout box in logical px from the top left of the view, without its own
/// pose: where its [Moved] widget was laid out, before the pose's transform. Ancestors' transforms
/// count. With [drawn], its own pose counts too: where the node is drawn now, as a scale about its
/// [Moved]'s alignment shifts its centre. With [origin], from the top left of [origin]'s layout
/// box instead, again without [origin]'s own pose. Null when [node] or [origin] is not on screen
/// in a laid-out [Moved].
Offset? place(GerakNode node, {GerakNode? origin, bool drawn = false}) {
  final probe = node._probe;
  if (probe == null || !probe.attached || !probe.hasSize) return null;
  final box = drawn ? _drawnInside(probe) : probe;
  final centre = box.localToGlobal(box.size.center(Offset.zero));
  if (origin == null) return centre;
  final from = origin._probe;
  if (from == null || !from.attached || !from.hasSize) return null;
  return from.globalToLocal(centre);
}

/// The box inside [probe] below its node's own transform, opacity, interaction gate and offstage:
/// the one drawn.
RenderBox _drawnInside(_RenderLayoutProbe probe) {
  RenderBox box = probe;
  while (box is RenderProxyBox &&
      (identical(box, probe) ||
          box is _RenderPoseBoundary ||
          box is RenderTransform ||
          box is RenderOpacity ||
          box is _RenderPoseInteraction ||
          box is RenderOffstage)) {
    final child = box.child;
    if (child == null || !child.hasSize) break;
    final last = box is RenderOffstage;
    box = child;
    // The Moved's Offstage is its innermost: below it is the app's own child.
    if (last) break;
  }
  return box;
}

/// Measures [elements]' layout places, runs [change] (a `setState` that moves them in the layout),
/// and lets each one glide from where it was to its new place instead of jumping.
///
/// After the next layout, each moved element runs `shift` by its old place less its new one on
/// [lane] (an `add` lane), tuned by [spring] or explicit [stiffness] and [damping] (which
/// override [spring] individually), so it is drawn where it was in that very frame and springs to
/// its new place. A second `relayout` mid-glide adds to what is left, so speed stays continuous.
/// When an element and one of its ancestors are both listed, the child shifts only by its move
/// within the ancestor. Elements not laid out before or after the change are skipped, and so are
/// elements whose node is not a [GerakNode].
///
/// Under reduced motion the elements are at their new places at once.
///
/// Call it from an event, a frame callback or a build, not while the tree is painting.
void relayout(
  Iterable<GerakElement<Object?>> elements,
  VoidCallback change, {
  String lane = relayoutLane,
  SpringOptions? spring,
  double? stiffness,
  double? damping,
}) {
  final batch = _RelayoutBatch(
    lane: lane,
    spring: spring,
    stiffness: stiffness,
    damping: damping,
  );
  for (final element in elements) {
    final node = element.node;
    if (node is! GerakNode) continue;
    final before = place(node);
    if (before == null) continue;
    batch.listed[node] = (element: element, before: before);
  }
  change();
  if (batch.listed.isEmpty) return;
  for (final node in batch.listed.keys) {
    node._batch?.drop(node);
    node._batch = batch;
    batch.waiting.add(node);
    // Painted next frame even when only its repaint boundary moved, so it can draw the glide.
    node._probe?.markNeedsPaint();
  }
  SchedulerBinding.instance
    ..addPostFrameCallback((_) => batch.finish())
    ..ensureVisualUpdate();
}

/// One [relayout]: the places before the change, resolved lazily as each probe paints after it.
/// Layout is clean while painting, so any listed node's new place can be read then, even an
/// ancestor's that has not painted yet (repaint boundaries paint deepest first).
final class _RelayoutBatch {
  final String lane;
  final SpringOptions? spring;
  final double? stiffness;
  final double? damping;

  /// Each listed node's element and layout centre before the change.
  final Map<GerakNode, ({GerakElement<Object?> element, Offset before})>
  listed = {};

  /// The listed nodes whose shift is still to start.
  final Set<GerakNode> waiting = {};
  final Map<GerakNode, Offset?> _moves = {};

  _RelayoutBatch({
    required this.lane,
    this.spring,
    this.stiffness,
    this.damping,
  });

  /// How far [node]'s layout centre moved, measured once.
  Offset? _moveOf(GerakNode node) => _moves.putIfAbsent(node, () {
    final after = place(node);
    final before = listed[node]?.before;
    return after == null || before == null ? null : after - before;
  });

  /// Starts [node]'s shift if it moved, and returns the offset to draw it at in this frame.
  Offset? take(GerakNode node, RenderObject probe) {
    if (node._batch == this) node._batch = null;
    if (!waiting.remove(node)) return null;
    // Measure every listed node at the first paint, before any of them draws a glide that its
    // descendants' measurements would include.
    if (_moves.isEmpty) listed.keys.forEach(_moveOf);
    final moved = _moveOf(node);
    if (moved == null) return null;
    var within = moved;
    for (var up = probe.parent; up != null; up = up.parent) {
      if (up is _RenderLayoutProbe && listed.containsKey(up.node)) {
        within = moved - (_moveOf(up.node) ?? Offset.zero);
        break;
      }
    }
    if (within.dx.abs() < 0.01 && within.dy.abs() < 0.01) return null;
    // Started while painting, so drawn from the next tick, after this probe paints the glide.
    holdMidFrameDraws(
      () => listed[node]!.element.run(
        shift,
        ShiftParams(
          x: -within.dx,
          y: -within.dy,
          spring: spring,
          stiffness: stiffness,
          damping: damping,
        ),
        lane: lane,
      ),
    );
    // Under reduced motion `shift` goes straight to its end, so there is no glide to draw the first
    // frame of: drawn at its old place, the node would stay there until something else moved it.
    final element = listed[node]!.element;
    final glides = [
      for (final (key, by) in [('x', within.dx), ('y', within.dy)])
        by.abs() >= 0.01 &&
            (element.signal(key).current - (node.pose[key] ?? 0)).abs() >= 0.01,
    ].contains(true);
    return glides ? -within : null;
  }

  /// Leaves [node] to a newer relayout.
  void drop(GerakNode node) => waiting.remove(node);

  /// After the frame: a node that did not paint (offstage, gone) is skipped.
  void finish() {
    for (final node in waiting) {
      if (node._batch == this) node._batch = null;
    }
    waiting.clear();
  }
}

/// Sits outside a [Moved]'s transform: its box is the node's layout box, and it draws the first
/// frame of a [relayout] glide.
final class _LayoutProbe extends SingleChildRenderObjectWidget {
  final GerakNode node;
  const _LayoutProbe({required this.node, super.child});

  @override
  _RenderLayoutProbe createRenderObject(BuildContext context) =>
      _RenderLayoutProbe(node);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLayoutProbe renderObject,
  ) => renderObject.node = node;
}

final class _RenderLayoutProbe extends RenderProxyBox {
  GerakNode _node;

  _RenderLayoutProbe(this._node);

  GerakNode get node => _node;
  set node(GerakNode value) {
    if (identical(value, _node)) return;
    if (_node._probe == this) _node._probe = null;
    _node = value;
    if (attached) _node._probe = this;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _node._probe = this;
  }

  @override
  void detach() {
    if (_node._probe == this) _node._probe = null;
    super.detach();
  }

  /// Where the child is drawn from its laid-out place in the first frame of a glide; zero
  /// otherwise. Kept until the next paint so taps and measurements agree with what is shown.
  Offset _shown = Offset.zero;

  @override
  void paint(PaintingContext context, Offset offset) {
    _shown = _node._batch?.take(_node, this) ?? Offset.zero;
    super.paint(context, offset + _shown);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.translateByDouble(_shown.dx, _shown.dy, 0, 1);
  }

  /// Like a transform, it skips its own bounds: the node may be drawn outside its layout box.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!hitTestChildren(result, position: position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_shown == Offset.zero) {
      return super.hitTestChildren(result, position: position);
    }
    return result.addWithPaintOffset(
      offset: _shown,
      position: position,
      hitTest: (result, transformed) =>
          super.hitTestChildren(result, position: transformed),
    );
  }
}

/// Whether [render] is the box a [Moved] measures its layout place with; for the scene check,
/// which looks below it for the drawn child. Not exported.
bool isLayoutProbe(RenderObject render) => render is _RenderLayoutProbe;
