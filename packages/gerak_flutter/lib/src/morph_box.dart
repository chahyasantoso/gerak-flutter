import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'widget.dart';

/// A paint-only morphing rounded-rectangle container driven directly by a
/// [GerakNode]'s container-transform pose keys (`width`, `height`, `radius`,
/// `radiusTL`, `radiusTR`, `radiusBR`, `radiusBL`).
///
/// Unlike layout-animated containers, [MorphBox] attaches its render object
/// directly to [node] and only calls `markNeedsPaint()` when pose keys change,
/// producing zero widget rebuilds and zero per-frame relayouts.
///
/// When [maxSize] is provided, the box lays out at
/// `constraints.constrain(maxSize!)` and constrains its [child] tightly to that
/// size; otherwise it lays out at [child]'s natural size. The active morph
/// rectangle is anchored inside the laid-out box using [alignment].
class MorphBox extends SingleChildRenderObjectWidget {
  /// The node whose pose drives the morphing width, height, and corner radii.
  final GerakNode node;

  /// Optional fixed layout size for standalone morph containers.
  ///
  /// When non-null, the box lays out at `constraints.constrain(maxSize!)` so
  /// the morph clip can grow and shrink within a stable layout footprint.
  /// When null, the box adopts [child]'s natural layout size.
  final Size? maxSize;

  /// Anchors the active morph rectangle inside the laid-out box.
  final AlignmentGeometry alignment;

  /// How [child] is clipped to the active rounded rectangle.
  final Clip clipBehavior;

  /// Corner radius used for any corner not specified by [node]'s pose (`radius`
  /// or per-corner `radiusTL`/`radiusTR`/`radiusBR`/`radiusBL`).
  final BorderRadius fallbackRadius;

  /// Optional surface color painted inside the active rounded rectangle behind
  /// [child].
  final Color? color;

  /// Creates a paint-clipped, zero-rebuild morphing container driven by [node].
  const MorphBox({
    super.key,
    required this.node,
    this.maxSize,
    this.alignment = Alignment.center,
    this.clipBehavior = Clip.antiAlias,
    this.fallbackRadius = BorderRadius.zero,
    this.color,
    required Widget super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMorphBox(
    node,
    maxSize,
    alignment,
    Directionality.maybeOf(context),
    clipBehavior,
    fallbackRadius,
    color,
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderMorphBox)
      ..node = node
      ..maxSize = maxSize
      ..alignment = alignment
      ..textDirection = Directionality.maybeOf(context)
      ..clipBehavior = clipBehavior
      ..fallbackRadius = fallbackRadius
      ..color = color;
  }
}

/// Whether [render] is the render object of a [MorphBox]. For `checkScene`.
bool isMorphBox(RenderObject render) => render is _RenderMorphBox;

/// Returns the current local paint rectangle and active [BorderRadius] of a
/// laid-out [MorphBox] render object, or `null` otherwise. For `checkScene`.
({Rect rect, BorderRadius radius})? morphBoxBoundsOf(RenderObject render) {
  if (render is! _RenderMorphBox || !render.attached || !render.hasSize) {
    return null;
  }
  return render.currentBounds;
}

/// Returns the surface fill [Color] of a [MorphBox] render object, or `null`
/// when [render] is not a [MorphBox] or has no fill color. For `checkScene`.
Color? morphBoxColorOf(RenderObject render) =>
    render is _RenderMorphBox ? render.color : null;

/// Returns the [GerakNode] driving a [MorphBox] render object, or `null` when
/// [render] is not a [MorphBox]. For `checkScene`.
GerakNode? morphBoxNodeOf(RenderObject render) =>
    render is _RenderMorphBox ? render.node : null;

double? _nonNegativeFinite(double? value) =>
    value == null || !value.isFinite ? null : math.max(0.0, value);

final class _RenderMorphBox extends RenderProxyBox {
  GerakNode _node;
  Size? _maxSize;
  AlignmentGeometry _alignment;
  TextDirection? _textDirection;
  Clip _clipBehavior;
  BorderRadius _fallbackRadius;
  Color? _color;
  ({Rect rect, BorderRadius radius})? _cachedBounds;

  _RenderMorphBox(
    this._node,
    this._maxSize,
    this._alignment,
    this._textDirection,
    this._clipBehavior,
    this._fallbackRadius,
    this._color,
  );

  GerakNode get node => _node;

  set node(GerakNode value) {
    if (identical(value, _node)) return;
    if (attached) _node.removeListener(_update);
    _node = value;
    if (attached) _node.addListener(_update);
    _update();
  }

  set maxSize(Size? value) {
    if (value == _maxSize) return;
    _maxSize = value;
    _cachedBounds = null;
    markNeedsLayout();
  }

  set alignment(AlignmentGeometry value) {
    if (value == _alignment) return;
    _alignment = value;
    _cachedBounds = null;
    markNeedsPaint();
  }

  set textDirection(TextDirection? value) {
    if (value == _textDirection) return;
    _textDirection = value;
    _cachedBounds = null;
    markNeedsPaint();
  }

  set clipBehavior(Clip value) {
    if (value == _clipBehavior) return;
    _clipBehavior = value;
    markNeedsPaint();
  }

  set fallbackRadius(BorderRadius value) {
    if (value == _fallbackRadius) return;
    _fallbackRadius = value;
    _cachedBounds = null;
    markNeedsPaint();
  }

  Color? get color => _color;

  set color(Color? value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  ({Rect rect, BorderRadius radius}) get currentBounds =>
      _cachedBounds ??= _computeBounds();

  ({Rect rect, BorderRadius radius}) _computeBounds() {
    final pose = _node.pose;
    final width = _nonNegativeFinite(pose['width']) ?? size.width;
    final height = _nonNegativeFinite(pose['height']) ?? size.height;
    final uniform = _nonNegativeFinite(pose['radius']);

    Radius corner(String key, Radius fallback) {
      final explicit = _nonNegativeFinite(pose[key]);
      if (explicit != null) return Radius.circular(explicit);
      if (uniform != null) return Radius.circular(uniform);
      return fallback;
    }

    final radius = BorderRadius.only(
      topLeft: corner('radiusTL', _fallbackRadius.topLeft),
      topRight: corner('radiusTR', _fallbackRadius.topRight),
      bottomRight: corner('radiusBR', _fallbackRadius.bottomRight),
      bottomLeft: corner('radiusBL', _fallbackRadius.bottomLeft),
    );
    final resolved = _alignment.resolve(_textDirection);
    final rect = resolved.inscribe(Size(width, height), Offset.zero & size);
    return (rect: rect, radius: radius);
  }

  void _update() {
    if (!hasSize) return;
    final next = _computeBounds();
    if (next == _cachedBounds) return;
    _cachedBounds = next;
    markNeedsPaint();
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
  void dispose() {
    layer = null;
    super.dispose();
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _maxSize?.width ?? super.computeMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _maxSize?.width ?? super.computeMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _maxSize?.height ?? super.computeMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _maxSize?.height ?? super.computeMaxIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    if (_maxSize != null) return constraints.constrain(_maxSize!);
    return super.computeDryLayout(constraints);
  }

  @override
  void performLayout() {
    if (_maxSize != null) {
      size = constraints.constrain(_maxSize!);
      child?.layout(BoxConstraints.tight(size), parentUsesSize: false);
    } else {
      super.performLayout();
    }
    _cachedBounds = _computeBounds();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final bounds = currentBounds;
    final rect = bounds.rect;
    if (rect.isEmpty) {
      layer = null;
      return;
    }
    final rrect = bounds.radius.toRRect(rect);
    if (_color != null) {
      context.canvas.drawRRect(rrect.shift(offset), Paint()..color = _color!);
    }
    if (child == null) {
      layer = null;
      return;
    }
    if (_clipBehavior == Clip.none) {
      layer = null;
      context.paintChild(child!, offset);
      return;
    }
    layer = context.pushClipRRect(
      needsCompositing,
      offset,
      rect,
      rrect,
      super.paint,
      clipBehavior: _clipBehavior,
      oldLayer: layer as ClipRRectLayer?,
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final bounds = currentBounds;
    if (bounds.rect.isEmpty) return false;
    final rrect = bounds.radius.toRRect(bounds.rect);
    if (!rrect.contains(position)) return false;
    if (hitTestChildren(result, position: position) || hitTestSelf(position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _clipBehavior == Clip.none ? null : currentBounds.rect;
}
