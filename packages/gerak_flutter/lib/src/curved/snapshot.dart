import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Holds the latest picture a [Snapshot] took of its child.
final class SnapshotImage extends ChangeNotifier {
  ui.Image? _image;
  double _ratio = 1;
  double _bleed = 0;
  RenderBox? _box;

  /// The child's latest picture, [ratio] pixels to each logical pixel; null until the first paint.
  ui.Image? get image => _image;
  double get ratio => _ratio;

  /// How far the picture reaches past the child's box on every side, for its shadow.
  double get bleed => _bleed;

  /// The child's box, laid out at its own size, for hit tests at a spot on the card.
  RenderBox? get box => _box;

  void _set(ui.Image image, double ratio, double bleed) {
    _image?.dispose();
    _image = image;
    _ratio = ratio;
    _bleed = bleed;
    notifyListeners();
  }

  @override
  void dispose() {
    _image?.dispose();
    _image = null;
    super.dispose();
  }
}

/// Called with each picture a [Snapshot] takes, or an `AsPicture` without a node, and the box it is
/// of, in debug builds only. The scene check listens, to find pictures taken again with nothing
/// changed.
@internal
void Function(RenderBox box, ui.Image picture)? debugOnSnapshotTaken;

/// Lays [child] out at its own size and takes a picture of it after every frame it repaints, into
/// [image]. The child stays a live widget: it builds, animates and repaints as usual, but is not
/// shown or hit itself. Something else draws the picture, and can pass taps to [SnapshotImage.box].
///
/// A picture costs far more than a repaint, and a child that rebuilds repaints even when nothing of
/// it changed. Keep the child's widget and pass the same one again when the widgets above it rebuild;
/// `checkScene(checkCost: true)` reports pictures taken again with nothing changed.
class Snapshot extends StatelessWidget {
  final SnapshotImage image;

  /// Pixels per logical pixel in the picture, on top of the screen's own ratio, so it stays sharp
  /// when drawn larger.
  final double oversample;

  /// How far past the child's box the picture reaches on every side, so a shadow painted outside
  /// the box is kept whole instead of cut square.
  final double bleed;

  final Widget child;

  const Snapshot({
    super.key,
    required this.image,
    this.oversample = 1.5,
    this.bleed = 0,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: _Hidden(
        child: _Capture(
          image: image,
          ratio: MediaQuery.devicePixelRatioOf(context) * oversample,
          bleed: bleed,
          child: child,
        ),
      ),
    ),
  );
}

/// Paints its child under a fully transparent layer: the child's own layer is still built, so a
/// picture can be taken of it, but nothing of it shows.
class _Hidden extends SingleChildRenderObjectWidget {
  const _Hidden({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHidden();
}

class _RenderHidden extends RenderProxyBox {
  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    layer = context.pushOpacity(
      offset,
      0,
      super.paint,
      oldLayer: layer as OpacityLayer?,
    );
  }
}

class _Capture extends SingleChildRenderObjectWidget {
  final SnapshotImage image;
  final double ratio;
  final double bleed;

  const _Capture({
    required this.image,
    required this.ratio,
    required this.bleed,
    super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCapture(image, ratio, bleed);

  @override
  void updateRenderObject(BuildContext context, _RenderCapture render) {
    render
      ..image = image
      ..ratio = ratio
      ..bleed = bleed;
  }
}

class _RenderCapture extends RenderProxyBox {
  SnapshotImage image;
  double ratio;
  double bleed;
  bool _waiting = false;

  _RenderCapture(this.image, this.ratio, this.bleed);

  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    image._box = this;
  }

  @override
  void detach() {
    if (identical(image._box, this)) image._box = null;
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    image._box = this;
    // Takes the picture once this frame is composited, so it shows what was just painted.
    if (_waiting) return;
    _waiting = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _waiting = false;
      if (!attached || debugNeedsPaint || !hasSize || size.isEmpty) return;
      final picture = (layer! as OffsetLayer).toImageSync(
        (Offset.zero & size).inflate(bleed),
        pixelRatio: ratio,
      );
      assert(() {
        debugOnSnapshotTaken?.call(this, picture);
        return true;
      }());
      image._set(picture, ratio, bleed);
    });
  }
}
