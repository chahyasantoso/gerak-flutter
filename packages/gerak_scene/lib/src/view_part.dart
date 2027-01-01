import 'dart:ui' show Rect, Size;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Shows in a view as large as [part] what [camera] shows in that part of a view of size [view], in
/// logical px from its top left.
///
/// For a model that fills only a part of a page: the graphics chip clears, resolves and mixes every
/// dot of a view, also where there is nothing. It follows [camera] when that moves. Points on the page
/// are still found with [camera] itself, as with `lensOf` and `pointOnPlane`.
Camera cameraOnPart(Camera camera, {required Size view, required Rect part}) {
  if (view.isEmpty || !view.isFinite) {
    throw ArgumentError.value(view, 'view', 'has no size');
  }
  if (part.isEmpty || !part.isFinite) {
    throw ArgumentError.value(part, 'part', 'has no size');
  }
  return _PartCamera(camera, view, part);
}

/// [part] as a scene can draw it without stretching it: it begins on a whole dot of the screen, and is
/// a whole number of dots large.
///
/// A scene draws in whole dots, rounded up, and stretches that picture over its view. In a view that
/// is no whole number of dots a model is a little too narrow, and trembles when the view moves. The
/// size is a hair less than whole, as anything above it would be rounded up once more.
///
/// The size depends only on the size of [part] and not on where it is, so a part that moves keeps its
/// own. Its right and bottom edge may lose less than a dot: leave a little room round the model.
Rect partInWholeDots(Rect part, {required double pixelRatio}) {
  if (part.isEmpty || !part.isFinite) {
    throw ArgumentError.value(part, 'part', 'has no size');
  }
  if (!(pixelRatio > 0 && pixelRatio.isFinite)) {
    throw ArgumentError.value(pixelRatio, 'pixelRatio', 'is not above 0');
  }
  // Less than anybody sees, and more than the error of a sum.
  const hair = .001;
  double start(double at) =>
      (at * pixelRatio + hair).floorToDouble() / pixelRatio;
  double length(double of) =>
      ((of * pixelRatio - hair).ceilToDouble() - hair) / pixelRatio;
  return Rect.fromLTWH(
    start(part.left),
    start(part.top),
    length(part.width),
    length(part.height),
  );
}

/// A camera that stands where [_whole] does, and shows a part of what that one shows.
final class _PartCamera extends Camera {
  final Camera _whole;
  final Size _view;
  final Rect _part;

  _PartCamera(this._whole, this._view, this._part);

  @override
  vm.Vector3 get position => _whole.position;

  @override
  vm.Vector3 get forward => _whole.forward;

  @override
  vm.Vector3 get up => _whole.up;

  @override
  vm.Matrix4 getViewMatrix() => _whole.getViewMatrix();

  @override
  CameraProjection get projection =>
      _PartProjection(_whole.projection, _view, _part);
}

/// [_whole] as it is for [_view], moved and enlarged so that [_part] fills the picture. The renderer
/// goes by the matrix of a projection and not by its type, so this works for every kind.
final class _PartProjection extends CameraProjection {
  final CameraProjection _whole;
  final Size _view;
  final Rect _part;

  _PartProjection(this._whole, this._view, this._part);

  @override
  vm.Matrix4 getProjectionMatrix(double aspectRatio, {vm.Vector2? jitter}) {
    // Clip space goes from -1 to 1, with y up. Jitter is a part of the picture that is drawn, so it
    // is not enlarged.
    final Size(:width, :height) = _view;
    final crop = vm.Matrix4.identity()
      ..setEntry(0, 0, width / _part.width)
      ..setEntry(1, 1, height / _part.height)
      ..setEntry(
        0,
        3,
        (width - _part.left - _part.right) / _part.width + (jitter?.x ?? 0),
      )
      ..setEntry(
        1,
        3,
        (_part.top + _part.bottom - height) / _part.height + (jitter?.y ?? 0),
      );
    return crop * _whole.getProjectionMatrixForViewport(_view.toSize2D())
        as vm.Matrix4;
  }
}
