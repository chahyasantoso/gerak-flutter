import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show GerakNode;

/// Fades [child] by [node]'s opacity as one picture, taken as the fade starts and drawn fainter or
/// stronger in each frame after.
///
/// A fade by the child's own colours sets all its text anew in every frame, which costs the thread
/// that builds the frames more than anything else in a page move but the 3D view. An opacity layer
/// costs an offscreen pass in every frame instead. A picture costs one such pass for the whole fade.
///
/// A child that changes as it fades is drawn in an opacity layer for that frame, and its picture is
/// taken again once it rests. What moves in a [RepaintBoundary] of its own inside the child holds
/// still until the fade ends. At rest the child is drawn as if this were not here.
///
/// Put it in a `Moved(selfFade: true)` of the same node, which moves the child and stops its taps.
class PictureFade extends SingleChildRenderObjectWidget {
  final GerakNode node;

  /// How far past the child's box the picture reaches on every side, for shadows drawn there.
  final double bleed;

  const PictureFade({
    super.key,
    required this.node,
    this.bleed = 0,
    required Widget super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderPictureFade(node, bleed, MediaQuery.devicePixelRatioOf(context));

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPictureFade renderObject,
  ) => renderObject
    ..node = node
    ..bleed = bleed
    ..pixelRatio = MediaQuery.devicePixelRatioOf(context);
}

/// Draws its child for a [PictureFade].
class RenderPictureFade extends RenderProxyBox {
  GerakNode _node;
  double _bleed;
  double _pixelRatio;

  /// The child's picture and the box it fills, about the child's own corner; null when there is
  /// none, or when the child has changed since.
  ({ui.Image image, Rect box})? _picture;

  /// Whether the child has asked to be painted since this last painted.
  bool _changed = true;

  /// Whether a call to [markNeedsPaint] comes from the node, not from the child.
  bool _fromNode = false;

  double _opacity;

  RenderPictureFade(this._node, this._bleed, this._pixelRatio)
    : _opacity = _node.opacity;

  set node(GerakNode value) {
    if (identical(value, _node)) return;
    if (attached) _node.removeListener(_update);
    _node = value;
    if (attached) _node.addListener(_update);
    _update();
  }

  set bleed(double value) {
    if (value == _bleed) return;
    _bleed = value;
    markNeedsPaint();
  }

  set pixelRatio(double value) {
    if (value == _pixelRatio) return;
    _pixelRatio = value;
    markNeedsPaint();
  }

  /// Whether the child shows as a picture now, for tests.
  bool get showsPicture => _picture != null;

  void _update() {
    final next = _node.opacity.clamp(0.0, 1.0);
    if (next == _opacity) return;
    _opacity = next;
    _fromNode = true;
    markNeedsPaint();
    _fromNode = false;
  }

  void _drop() {
    _picture?.image.dispose();
    _picture = null;
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _node.addListener(_update);
    _update();
  }

  @override
  void detach() {
    _node.removeListener(_update);
    _drop();
    _changed = true;
    super.detach();
  }

  @override
  void dispose() {
    _drop();
    super.dispose();
  }

  // A child that needs painting says so here, on its way up to the nearest boundary.
  @override
  void markNeedsPaint() {
    if (!_fromNode) _changed = true;
    super.markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null || size.isEmpty) return;
    if (_opacity <= 0 || _opacity >= 1) {
      _drop();
      // The next fade starts with a picture of the child as it is then.
      _changed = false;
      if (_opacity >= 1) super.paint(context, offset);
      return;
    }
    if (_changed) {
      _drop();
      _changed = false;
      context.pushOpacity(offset, (_opacity * 255).round(), super.paint);
      return;
    }
    final (:image, :box) = _picture ??= _take();
    context.canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      box.shift(offset),
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, _opacity)
        ..filterQuality = FilterQuality.low,
    );
  }

  /// Takes the child's picture, its pixels on the screen's own, so its words stay as sharp as the
  /// child's.
  ({ui.Image image, Rect box}) _take() {
    final at = localToGlobal(Offset.zero) * _pixelRatio;
    final corner = Offset(
      ((at.dx - _bleed * _pixelRatio).floorToDouble() - at.dx) / _pixelRatio,
      ((at.dy - _bleed * _pixelRatio).floorToDouble() - at.dy) / _pixelRatio,
    );
    final box = Rect.fromLTWH(
      corner.dx,
      corner.dy,
      ((size.width + _bleed - corner.dx) * _pixelRatio).ceil() / _pixelRatio,
      ((size.height + _bleed - corner.dy) * _pixelRatio).ceil() / _pixelRatio,
    );
    final layer = OffsetLayer();
    final context = PaintingContext(layer, box);
    super.paint(context, Offset.zero);
    // As Flutter's own SnapshotWidget ends its recording.
    // ignore: invalid_use_of_protected_member
    context.stopRecordingIfNeeded();
    final image = layer.toImageSync(box, pixelRatio: _pixelRatio);
    layer.dispose();
    return (image: image, box: box);
  }
}
