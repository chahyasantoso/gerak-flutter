import 'dart:math' as math;

import '../core/types.dart';

/// Unit quaternion `w + xi + yj + zk`.
typedef Quaternion = ({double w, double x, double y, double z});

double _radiansOf(double degrees) =>
    degrees.isFinite ? (degrees.remainder(360) * math.pi) / 180 : 0;

/// Unit quaternion of a Z-X-Y Euler triple ([rotate], [rotateX], [rotateY] in degrees) without
/// allocating a [Pose] map.
Quaternion quaternionFromEuler3dAngles({
  double rotate = 0,
  double rotateX = 0,
  double rotateY = 0,
}) {
  final z = _radiansOf(rotate) / 2;
  final x = _radiansOf(rotateX) / 2;
  final y = _radiansOf(rotateY) / 2;
  final cz = math.cos(z);
  final sz = math.sin(z);
  final cx = math.cos(x);
  final sx = math.sin(x);
  final cy = math.cos(y);
  final sy = math.sin(y);
  final w = cz * cx;
  final i = cz * sx;
  final j = sz * sx;
  final k = sz * cx;
  return (
    w: w * cy - j * sy,
    x: i * cy - k * sy,
    y: w * sy + j * cy,
    z: k * cy + i * sy,
  );
}

/// Unit quaternion of a Z-X-Y Euler triple (`rotate`, `rotateX`, `rotateY` in degrees).
Quaternion quaternionFromEuler3d(Pose pose) => quaternionFromEuler3dAngles(
  rotate: pose['rotate'] ?? 0,
  rotateX: pose['rotateX'] ?? 0,
  rotateY: pose['rotateY'] ?? 0,
);

/// Degrees of the one rotation between two poses' turns, the short way round; missing keys count as 0.
double turnBetween(Pose a, Pose b) {
  final qa = quaternionFromEuler3d(a);
  final qb = quaternionFromEuler3d(b);
  final dot = math.min(
    1.0,
    (qa.w * qb.w + qa.x * qb.x + qa.y * qb.y + qa.z * qb.z).abs(),
  );
  return (2 * math.acos(dot) * 180) / math.pi;
}
