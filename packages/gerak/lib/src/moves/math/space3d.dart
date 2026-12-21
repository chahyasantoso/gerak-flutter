import 'dart:math' as math;

const _epsilon = 1e-9;

/// The Euler order of gerak's 3D turns: `Rz(rotate) * Rx(rotateX) * Ry(rotateY)`, as Three.js
/// names it.
const eulerOrder3d = 'ZXY';

/// A point in world units.
final class Point3d {
  /// World coordinates.
  final double x, y, z;
  const Point3d(this.x, this.y, this.z);

  @override
  bool operator ==(Object other) =>
      other is Point3d && other.x == x && other.y == y && other.z == z;

  @override
  int get hashCode => Object.hash(x, y, z);

  @override
  String toString() => 'Point3d($x, $y, $z)';
}

/// The size of the view a lens draws into, in logical px.
final class Stage3d {
  /// Width and height in logical px.
  final double width, height;
  const Stage3d(this.width, this.height);
}

/// A camera for [project3d]: world position, turn in degrees (in [eulerOrder3d]), and vertical
/// field of view in degrees.
///
/// A right-handed lens (the default, as in Three.js and flutter_scene from 0.25) looks along its
/// own -z with +x to the right of the view; `lensOf` in gerak_scene makes one from a flutter_scene
/// camera. A [leftHanded] lens looks along its own +z with +x to the right, as flutter_scene's
/// camera did before 0.25.
final class Lens3d {
  /// Where the lens is, in world units.
  final double x, y, z;

  /// How the lens is turned, in degrees, in [eulerOrder3d].
  final double rotate, rotateX, rotateY;

  /// Vertical field of view in degrees, above 0 and below 180.
  final double fov;

  /// Width over height of the image; null to take the stage's.
  final double? aspect;

  /// Whether the lens looks along its own +z with +x to the right, as flutter_scene's camera did
  /// before 0.25; false looks along -z, as Three.js and flutter_scene 0.25 do.
  final bool leftHanded;

  const Lens3d({
    this.x = 0,
    this.y = 0,
    this.z = 0,
    this.rotate = 0,
    this.rotateX = 0,
    this.rotateY = 0,
    required this.fov,
    this.aspect,
    this.leftHanded = false,
  });

  /// This lens with a new [fov] or [aspect].
  Lens3d copyWith({double? fov, double? aspect}) => Lens3d(
    x: x,
    y: y,
    z: z,
    rotate: rotate,
    rotateX: rotateX,
    rotateY: rotateY,
    fov: fov ?? this.fov,
    aspect: aspect ?? this.aspect,
    leftHanded: leftHanded,
  );
}

/// World-unit width and height a stage spans at some depth in front of a lens, and world units per
/// logical px there.
typedef ViewSize3d = ({double width, double height, double unitsPerPx});

/// Where a world point lands on a stage, in px from its top left, its depth along the view, and
/// whether it is in front of the lens.
typedef Projected3d = ({double x, double y, double depth, bool visible});

/// Degrees as radians, wrapped to one turn; a non-finite angle is 0.
double radiansOf(double degrees) =>
    degrees.isFinite ? (degrees % 360) * math.pi / 180 : 0;

/// Radians as degrees.
double degreesOf(double radians) => radians * 180 / math.pi;

/// Row-major 3x3 rotation matrix `Rz(rotate) * Rx(rotateX) * Ry(rotateY)`, angles in degrees.
List<double> matrixFromEuler3d({
  double rotate = 0,
  double rotateX = 0,
  double rotateY = 0,
}) {
  final z = radiansOf(rotate);
  final x = radiansOf(rotateX);
  final y = radiansOf(rotateY);
  final cz = math.cos(z), sz = math.sin(z);
  final cx = math.cos(x), sx = math.sin(x);
  final cy = math.cos(y), sy = math.sin(y);
  return [
    cz * cy - sz * sx * sy,
    -sz * cx,
    cz * sy + sz * sx * cy,
    sz * cy + cz * sx * sy,
    cz * cx,
    sz * sy - cz * sx * cy,
    -cx * sy,
    sx,
    cx * cy,
  ];
}

/// The turn, in degrees, whose [matrixFromEuler3d] is the row-major rotation [m]. At a quarter
/// turn of `rotateX`, where `rotate` and `rotateY` share one axis, `rotateY` is 0.
({double rotate, double rotateX, double rotateY}) euler3dFromMatrix(
  List<double> m,
) {
  if (m.length != 9 || !m.every((v) => v.isFinite)) {
    throw RangeError('euler3dFromMatrix: expected 9 finite numbers.');
  }
  final x = math.asin(m[7].clamp(-1.0, 1.0));
  if ((m[7]).abs() < 1 - 1e-12) {
    return (
      rotate: degreesOf(math.atan2(-m[1], m[4])),
      rotateX: degreesOf(x),
      rotateY: degreesOf(math.atan2(-m[6], m[8])),
    );
  }
  return (
    rotate: degreesOf(math.atan2(m[3], m[0])),
    rotateX: degreesOf(x),
    rotateY: 0,
  );
}

({double focal, double aspect}) _focalAndAspect(
  String who,
  Lens3d lens,
  Stage3d stage,
) {
  if (!(lens.fov > 0 && lens.fov < 180)) {
    throw RangeError('$who: fov must be above 0 and below 180.');
  }
  if (!(stage.width > 0 && stage.height > 0)) {
    throw RangeError('$who: the stage needs a size.');
  }
  final aspect = lens.aspect ?? stage.width / stage.height;
  if (!(aspect > 0) || !aspect.isFinite) {
    throw RangeError('$who: aspect must be finite and above 0.');
  }
  return (focal: 1 / math.tan(lens.fov * math.pi / 360), aspect: aspect);
}

List<double> _turnOf(Lens3d lens) => matrixFromEuler3d(
  rotate: lens.rotate,
  rotateX: lens.rotateX,
  rotateY: lens.rotateY,
);

/// Visible world-unit width and height, and world units per logical px, at [depth] in front of
/// [lens] on [stage]. Use it to size a plane that fills the view, or to turn a px distance into
/// world units at that depth.
ViewSize3d viewSize3d(Lens3d lens, Stage3d stage, double depth) {
  final (:focal, :aspect) = _focalAndAspect('viewSize3d', lens, stage);
  if (!(depth > _epsilon) || !depth.isFinite) {
    throw RangeError('viewSize3d: depth must be in front of the lens.');
  }
  final height = 2 * depth / focal;
  final width = height * aspect;
  return (width: width, height: height, unitsPerPx: height / stage.height);
}

/// Where world [point] lands on [stage], in px from its top left. `visible` is false at or behind
/// [lens], and x and y are then the stage's centre.
Projected3d project3d(Point3d point, Lens3d lens, Stage3d stage) {
  if (![point.x, point.y, point.z].every((v) => v.isFinite)) {
    throw RangeError('project3d: the point must be finite.');
  }
  final (:focal, :aspect) = _focalAndAspect('project3d', lens, stage);
  final turn = _turnOf(lens);
  final dx = point.x - lens.x;
  final dy = point.y - lens.y;
  final dz = point.z - lens.z;
  final right = turn[0] * dx + turn[3] * dy + turn[6] * dz;
  final up = turn[1] * dx + turn[4] * dy + turn[7] * dz;
  final along = turn[2] * dx + turn[5] * dy + turn[8] * dz;
  final depth = lens.leftHanded ? along : -along;
  final visible = depth > _epsilon;
  final across = visible ? right * focal / (aspect * depth) : 0.0;
  final down = visible ? up * focal / depth : 0.0;
  return (
    x: (across + 1) / 2 * stage.width,
    y: (1 - down) / 2 * stage.height,
    depth: depth,
    visible: visible,
  );
}

/// The world point that [project3d] draws at [point] (px from [stage]'s top left), [depth] along
/// the view from [lens]. Use it to put a pointer on a world plane, or to place something at a px
/// position at a chosen depth.
Point3d unproject3d(
  ({double x, double y}) point,
  Lens3d lens,
  Stage3d stage,
  double depth,
) {
  final (:focal, :aspect) = _focalAndAspect('unproject3d', lens, stage);
  if (!(depth > _epsilon) || !depth.isFinite) {
    throw RangeError('unproject3d: depth must be in front of the lens.');
  }
  final turn = _turnOf(lens);
  final across = point.x / stage.width * 2 - 1;
  final down = 1 - point.y / stage.height * 2;
  final right = across * aspect * depth / focal;
  final up = down * depth / focal;
  final back = lens.leftHanded ? depth : -depth;
  return Point3d(
    lens.x + turn[0] * right + turn[1] * up + turn[2] * back,
    lens.y + turn[3] * right + turn[4] * up + turn[5] * back,
    lens.z + turn[6] * right + turn[7] * up + turn[8] * back,
  );
}
