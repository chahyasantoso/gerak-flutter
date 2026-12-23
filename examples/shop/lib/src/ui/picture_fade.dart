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
/// The parts of the child that overlap fade as one, unless [FadesApart] sets one of them apart.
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

/// Fades [child] apart from the rest of the [PictureFade] it is in, as a second picture over the
/// first, so what is under it shows through as both fade. It is drawn outside any clip or layer
/// between the two, and over whatever comes after it.
class FadesApart extends SingleChildRenderObjectWidget {
  const FadesApart({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFadesApart();
}

/// The parts set apart while a [RenderPictureFade] paints its fading child, and where each is;
/// null at any other time.
List<(_RenderFadesApart, Offset)>? _apart;

class _RenderFadesApart extends RenderProxyBox {
  @override
  void paint(PaintingContext context, Offset offset) {
    if (_apart case final apart?) {
      apart.add((this, offset));
    } else {
      super.paint(context, offset);
    }
  }
}

/// Draws its child for a [PictureFade].
class RenderPictureFade extends RenderProxyBox {
  GerakNode _node;
  double _bleed;
  double _pixelRatio;

  /// The child's picture and one of each part set apart from it, all of the same [_box]; empty
  /// when there are none, or when the child has changed since.
  List<ui.Image> _pictures = const [];

  /// The box each picture fills, about the child's own corner.
  Rect _box = Rect.zero;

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
  bool get showsPicture => _pictures.isNotEmpty;

  void _update() {
    final next = _node.opacity.clamp(0.0, 1.0);
    if (next == _opacity) return;
    _opacity = next;
    _fromNode = true;
    markNeedsPaint();
    _fromNode = false;
  }

  void _drop() {
    for (final picture in _pictures) {
      picture.dispose();
    }
    _pictures = const [];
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
      _paintParts(
        (paint) => context.pushOpacity(offset, (_opacity * 255).round(), paint),
      );
      return;
    }
    if (_pictures.isEmpty) _take();
    final faded = Paint()
      ..color = Color.fromRGBO(0, 0, 0, _opacity)
      ..filterQuality = FilterQuality.low;
    for (final picture in _pictures) {
      context.canvas.drawImageRect(
        picture,
        Rect.fromLTWH(
          0,
          0,
          picture.width.toDouble(),
          picture.height.toDouble(),
        ),
        _box.shift(offset),
        faded,
      );
    }
  }

  /// Hands [each] the child's painter, then that of every part set apart from it.
  void _paintParts(void Function(PaintingContextCallback paint) each) {
    final apart = <(_RenderFadesApart, Offset)>[];
    each((context, offset) {
      _apart = apart;
      try {
        super.paint(context, offset);
      } finally {
        _apart = null;
      }
    });
    for (final (part, at) in apart) {
      each((context, _) => part.paint(context, at));
    }
  }

  /// Takes the pictures, their pixels on the screen's own, so words stay as sharp as the child's.
  void _take() {
    final at = localToGlobal(Offset.zero) * _pixelRatio;
    final corner = Offset(
      ((at.dx - _bleed * _pixelRatio).floorToDouble() - at.dx) / _pixelRatio,
      ((at.dy - _bleed * _pixelRatio).floorToDouble() - at.dy) / _pixelRatio,
    );
    _box = Rect.fromLTWH(
      corner.dx,
      corner.dy,
      ((size.width + _bleed - corner.dx) * _pixelRatio).ceil() / _pixelRatio,
      ((size.height + _bleed - corner.dy) * _pixelRatio).ceil() / _pixelRatio,
    );
    final pictures = <ui.Image>[];
    _paintParts((paint) {
      final layer = OffsetLayer();
      final context = PaintingContext(layer, _box);
      paint(context, Offset.zero);
      // As Flutter's own SnapshotWidget ends its recording.
      // ignore: invalid_use_of_protected_member
      context.stopRecordingIfNeeded();
      pictures.add(layer.toImageSync(_box, pixelRatio: _pixelRatio));
      layer.dispose();
    });
    _pictures = pictures;
  }
}
