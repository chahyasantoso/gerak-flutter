import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'curved/snapshot.dart' show debugOnSnapshotTaken;
import 'widget.dart';

/// Draws [child] as a picture while it fades or changes size, so that a frame only draws the picture
/// and not the child.
///
/// **To fade,** give it the [node] whose opacity fades it. It takes the picture as the fade starts
/// and draws it fainter or stronger in each frame after. At rest the child is drawn as if this were
/// not here. Put it in a `Moved(selfFade: true)` of the same node, which moves the child and stops
/// its taps:
///
/// ```dart
/// Moved(node: panel, selfFade: true, child: AsPicture(node: panel, child: const Filters()));
/// ```
///
/// **To change size,** leave [node] out: the child is a picture all the time. Something around it
/// scales it, such as a [FittedBox] in a box that flies. Text drawn live is drawn anew at every size
/// on the way; its picture is only scaled:
///
/// ```dart
/// FittedBox(child: AsPicture(oversample: 1.5, child: Text(name, style: style)));
/// ```
///
/// A child that changes is taken again: a fading one is drawn in an opacity layer for that frame, and
/// taken in the next frame it rests. So a picture suits a child that rests while it moves. What moves
/// in a [RepaintBoundary] of its own inside the child stands still in the picture. A child with a
/// view of the phone's own in it, such as a map, can't be taken and is drawn live.
///
/// The parts of the child that overlap fade as one, unless [FadesApart] sets one of them apart.
class AsPicture extends SingleChildRenderObjectWidget {
  /// Fades the child by its opacity; when null, the child is always a picture, at full strength.
  final GerakNode? node;

  /// Pixels per logical pixel in the picture, on top of the screen's own ratio. Give the largest
  /// scale the child is shown at, so that it stays sharp there. The memory a picture takes grows with
  /// its square.
  final double oversample;

  /// How far past the child's box the picture reaches on every side, for shadows drawn there.
  final double bleed;

  /// Optional per-side bleed past the child's box, overriding [bleed] when set so a child that
  /// only overflows sideways does not pay for vertical picture area.
  final EdgeInsets? bleedInsets;

  /// Draws [child] as a picture.
  const AsPicture({
    super.key,
    this.node,
    this.oversample = 1,
    this.bleed = 0,
    this.bleedInsets,
    required Widget super.child,
  }) : assert(oversample > 0),
       assert(bleed >= 0);

  EdgeInsets get _resolvedBleed => bleedInsets ?? EdgeInsets.all(bleed);

  @override
  RenderAsPicture createRenderObject(BuildContext context) => RenderAsPicture(
    node: node,
    pixelRatio: MediaQuery.devicePixelRatioOf(context) * oversample,
    bleed: bleed,
    bleedInsets: _resolvedBleed,
  );

  @override
  void updateRenderObject(BuildContext context, RenderAsPicture renderObject) =>
      renderObject
        ..node = node
        ..pixelRatio = MediaQuery.devicePixelRatioOf(context) * oversample
        ..bleedInsets = _resolvedBleed;
}

/// Fades [child] apart from the rest of the [AsPicture] it is in, as a second picture over the
/// first, so what is under it shows through as both fade. It is drawn outside any clip or layer
/// between the two, and over whatever comes after it.
class FadesApart extends SingleChildRenderObjectWidget {
  /// Sets [child] apart.
  const FadesApart({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFadesApart();
}

/// The parts set apart while a [RenderAsPicture] paints its child in parts, and where each is; null
/// at any other time.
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

/// How an [AsPicture] shows its child.
sealed class _Look {
  const _Look();

  factory _Look.of(GerakNode? node) {
    if (node == null) return const _Always();
    final opacity = node.opacity;
    if (opacity <= 0) return const _Unseen();
    final pose = node.pose;
    final scale = pose['scale'] ?? 1;
    final scaleX = pose['scaleX'] ?? scale;
    final scaleY = pose['scaleY'] ?? scale;
    final scaled = (scaleX - 1).abs() > 1e-4 || (scaleY - 1).abs() > 1e-4;
    if (opacity < 1) return _Fading(opacity, scaled: scaled);
    if (scaled) return const _Scaled();
    return const _Live();
  }
}

/// Not at all: it has faded out.
final class _Unseen extends _Look {
  const _Unseen();
}

/// As it is, at rest.
final class _Live extends _Look {
  const _Live();
}

/// As a picture of this strength, between 0 and 1.
final class _Fading extends _Look {
  final double opacity;
  final bool scaled;

  const _Fading(this.opacity, {this.scaled = false});

  @override
  bool operator ==(Object other) =>
      other is _Fading && other.opacity == opacity && other.scaled == scaled;

  @override
  int get hashCode => Object.hash(opacity, scaled);
}

/// As a picture at full strength while its node scales, returning live at scale 1.
final class _Scaled extends _Look {
  const _Scaled();
}

/// As a picture at full strength, for something around it to scale.
final class _Always extends _Look {
  const _Always();
}

/// Draws its child for an [AsPicture].
class RenderAsPicture extends RenderProxyBox {
  GerakNode? _node;
  double _pixelRatio;
  EdgeInsets _bleedInsets;
  _Look _look;

  /// The child's picture and one of each part set apart from it, all of the same [_box]; empty
  /// when there are none, or when the child has changed since.
  List<ui.Image> _pictures = const [];

  /// The box each picture fills, about the child's own corner.
  Rect _box = Rect.zero;

  /// Whether the child has asked to be painted since this last painted.
  bool _changed = true;

  /// Whether a call to [markNeedsPaint] comes from the node, not from the child.
  bool _fromNode = false;

  /// Draws its child as [AsPicture] says, with [pixelRatio] pixels to each logical one.
  RenderAsPicture({
    GerakNode? node,
    required this._pixelRatio,
    double bleed = 0,
    EdgeInsets? bleedInsets,
  }) : _node = node,
       _bleedInsets = bleedInsets ?? EdgeInsets.all(bleed),
       _look = _Look.of(node);

  set node(GerakNode? value) {
    if (identical(value, _node)) return;
    if (attached) _node?.removeListener(_update);
    _node = value;
    if (attached) _node?.addListener(_update);
    _update();
  }

  set pixelRatio(double value) {
    if (value == _pixelRatio) return;
    _pixelRatio = value;
    markNeedsPaint();
  }

  set bleed(double value) => bleedInsets = EdgeInsets.all(value);

  set bleedInsets(EdgeInsets value) {
    if (value == _bleedInsets) return;
    _bleedInsets = value;
    markNeedsPaint();
  }

  /// Whether the child shows as a picture now, for the scene check and tests.
  bool get showsPicture => _pictures.isNotEmpty;

  /// The opacity this picture draws its child at (`1` when [node] is null), for the scene check.
  double get opacity => _node?.opacity ?? 1;

  void _update() {
    final next = _Look.of(_node);
    if (next == _look) return;
    _look = next;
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
    _node?.addListener(_update);
    _update();
  }

  @override
  void detach() {
    _node?.removeListener(_update);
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
    final changed = _changed;
    _changed = false;
    if (changed) _drop();
    switch (_look) {
      case _Unseen():
        _drop();
      case _Live():
        // The next fade starts with a picture of the child as it is then.
        _drop();
        super.paint(context, offset);
      case _Fading(:final opacity, :final scaled):
        // A child that changes in every frame would have its picture taken for one frame each.
        if (changed || !_ready()) {
          _paintParts(
            (paint) =>
                context.pushOpacity(offset, (opacity * 255).round(), paint),
          );
        } else {
          // It stays about its size unless scaled, so it needs smaller copies only when scaled.
          _show(
            context,
            offset,
            opacity,
            scaled ? FilterQuality.medium : FilterQuality.low,
          );
        }
      case _Scaled():
      case _Always():
        // Nothing may ask for another frame here, as the box around it moves without it.
        if (_ready()) {
          _show(context, offset, 1, FilterQuality.medium);
        } else {
          super.paint(context, offset);
        }
    }
  }

  void _show(
    PaintingContext context,
    Offset offset,
    double opacity,
    FilterQuality quality,
  ) {
    final paint = Paint()
      ..color = Color.fromRGBO(0, 0, 0, opacity)
      ..filterQuality = quality;
    for (final picture in _pictures) {
      context.canvas.drawImageRect(
        picture,
        Offset.zero & Size(picture.width.toDouble(), picture.height.toDouble()),
        _box.shift(offset),
        paint,
      );
    }
  }

  /// Hands [each] the child's painter, then that of every part set apart from it.
  void _paintParts(void Function(PaintingContextCallback paint) each) {
    final apart = <(_RenderFadesApart, Offset)>[];
    each((context, offset) {
      final outer = _apart;
      _apart = apart;
      try {
        super.paint(context, offset);
      } finally {
        _apart = outer;
      }
    });
    for (final (part, at) in apart) {
      each((context, _) => part.paint(context, at));
    }
  }

  /// Whether there are pictures to draw, taken now if there were none. False for a child that can't
  /// be taken.
  bool _ready() {
    if (_pictures.isEmpty) _take();
    return _pictures.isNotEmpty;
  }

  /// Takes the pictures, their pixels on the screen's own, so words stay as sharp as the child's.
  void _take() {
    final at = localToGlobal(Offset.zero) * _pixelRatio;
    final corner = Offset(
      ((at.dx - _bleedInsets.left * _pixelRatio).floorToDouble() - at.dx) /
          _pixelRatio,
      ((at.dy - _bleedInsets.top * _pixelRatio).floorToDouble() - at.dy) /
          _pixelRatio,
    );
    _box = Rect.fromLTWH(
      corner.dx,
      corner.dy,
      ((size.width + _bleedInsets.right - corner.dx) * _pixelRatio).ceil() /
          _pixelRatio,
      ((size.height + _bleedInsets.bottom - corner.dy) * _pixelRatio).ceil() /
          _pixelRatio,
    );
    final pictures = <ui.Image>[];
    var whole = true;
    _paintParts((paint) {
      final layer = OffsetLayer();
      final context = PaintingContext(layer, _box);
      paint(context, Offset.zero);
      // As Flutter's own SnapshotWidget ends its recording.
      // ignore: invalid_use_of_protected_member
      context.stopRecordingIfNeeded();
      if (layer.supportsRasterization()) {
        pictures.add(layer.toImageSync(_box, pixelRatio: _pixelRatio));
      } else {
        whole = false;
      }
      layer.dispose();
    });
    _pictures = pictures;
    if (!whole) _drop();
    assert(() {
      // A fade takes a new picture each time it starts; one that is always a picture should not.
      if (_node == null && _pictures.isNotEmpty) {
        debugOnSnapshotTaken?.call(this, _pictures.first);
      }
      return true;
    }());
  }
}
