import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:gerak/gerak.dart';

const _turnKeys = ['rotate', 'rotateX', 'rotateY'];

/// Keys the transform reads; the rest go to opacity or to the app.
const transformKeys = {
  'x',
  'y',
  'depth',
  'perspective',
  'rotate',
  'rotateX',
  'rotateY',
  'scale',
  'scaleX',
  'scaleY',
};

/// The keys of [pose] that neither its transform nor the opacity takes: what is left for a painter
/// or a builder. Not exported.
Pose numbersOf(Pose pose) => {
  for (final MapEntry(:key, :value) in pose.entries)
    if (key != 'opacity' && !transformKeys.contains(key)) key: value,
};

double? _finite(Pose pose, String name) {
  final value = pose[name];
  return value != null && value.isFinite ? value : null;
}

/// The pose as one matrix, in CSS order: perspective, translate, turns in Z, X then Y order, then
/// scale, scaleX and scaleY. Degrees for turns, logical pixels for moves. Null when it has none.
Matrix4? poseTransform(Pose pose) {
  if (!pose.keys.any(transformKeys.contains)) return null;
  final matrix = Matrix4.identity();
  final perspective = _finite(pose, 'perspective');
  if (perspective != null && perspective > 0) {
    matrix.setEntry(3, 2, -1 / perspective);
  }
  matrix.translateByDouble(
    _finite(pose, 'x') ?? 0,
    _finite(pose, 'y') ?? 0,
    _finite(pose, 'depth') ?? 0,
    1,
  );
  for (final key in _turnKeys) {
    final degrees = _finite(pose, key);
    if (degrees == null) continue;
    final turn = degrees * math.pi / 180;
    switch (key) {
      case 'rotate':
        matrix.rotateZ(turn);
      case 'rotateX':
        matrix.rotateX(turn);
      case 'rotateY':
        matrix.rotateY(turn);
    }
  }
  final scale = _finite(pose, 'scale') ?? 1;
  final sx = scale * (_finite(pose, 'scaleX') ?? 1);
  final sy = scale * (_finite(pose, 'scaleY') ?? 1);
  if (sx != 1 || sy != 1) matrix.scaleByDouble(sx, sy, 1, 1);
  return matrix;
}
