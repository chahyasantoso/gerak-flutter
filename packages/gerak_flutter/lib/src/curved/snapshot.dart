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
  void updateRenderObject(BuildContext context, _RenderCapture render) =>
      render.takeFor(image, ratio, bleed);
}

/// A layer that says when it is made up anew for the screen: when anything in it was painted again,
/// also behind a repaint boundary, of which no render object above hears. Flutter hands the screen
/// what it had for a layer in which nothing changed.
final class _TellingLayer extends OffsetLayer {
  final VoidCallback onChanged;
  _TellingLayer(this.onChanged);

  @override
  void addToScene(ui.SceneBuilder builder) {
    onChanged();
    super.addToScene(builder);
  }
}

/// Whether [layer] holds one that is made up anew for every frame, changed or not.
bool _holdsFollower(ContainerLayer layer) {
  for (var at = layer.firstChild; at != null; at = at.nextSibling) {
    if (at is FollowerLayer) return true;
    if (at is ContainerLayer && _holdsFollower(at)) return true;
  }
  return false;
}

class _RenderCapture extends RenderProxyBox {
  SnapshotImage _image;
  double _ratio;
  double _bleed;
  final _child = LayerHandle<_TellingLayer>();

  /// Whether a picture is to be taken after this frame, or is being taken.
  bool _waiting = false;

  _RenderCapture(this._image, this._ratio, this._bleed);

  void takeFor(SnapshotImage image, double ratio, double bleed) {
    if (identical(image, _image) && ratio == _ratio && bleed == _bleed) return;
    if (!identical(image, _image)) _letGo();
    _image = image;
    _ratio = ratio;
    _bleed = bleed;
    if (attached) _image._box = this;
    markNeedsPaint();
  }

  void _letGo() {
    if (identical(_image._box, this)) _image._box = null;
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _image._box = this;
  }

  @override
  void detach() {
    _letGo();
    super.detach();
  }

  @override
  void dispose() {
    _child.layer = null;
    super.dispose();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _image._box = this;
    context.pushLayer(
      _child.layer ??= _TellingLayer(_onChangedInside),
      super.paint,
      offset,
    );
    _takeSoon();
  }

  void _onChangedInside() {
    // With a follower in it this is told in every frame, and as a new picture asks for the next
    // frame, that would never end.
    if (!_waiting && !_holdsFollower(_child.layer!)) _takeSoon();
  }

  /// Takes the picture once this frame is composited, so it shows what was just painted.
  void _takeSoon() {
    if (_waiting) return;
    _waiting = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      try {
        _take();
      } finally {
        _waiting = false;
      }
    });
  }

  void _take() {
    if (!attached || debugNeedsPaint || !hasSize || size.isEmpty) return;
    final picture = (layer! as OffsetLayer).toImageSync(
      (Offset.zero & size).inflate(_bleed),
      pixelRatio: _ratio,
    );
    assert(() {
      debugOnSnapshotTaken?.call(this, picture);
      return true;
    }());
    _image._set(picture, _ratio, _bleed);
  }
}
