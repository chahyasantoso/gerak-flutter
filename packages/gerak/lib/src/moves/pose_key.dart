import 'dart:math' as math;

import '../core/compose.dart';
import '../core/types.dart';

/// Zero-cost typed pose key that is directly assignable to [String].
extension type const PoseKey(String name) implements String {
  /// Horizontal offset in logical pixels.
  static const PoseKey x = PoseKey('x');

  /// Vertical offset in logical pixels.
  static const PoseKey y = PoseKey('y');

  /// Depth offset in logical pixels.
  static const PoseKey z = PoseKey('z');

  /// 2D rotation in degrees.
  static const PoseKey rotate = PoseKey('rotate');

  /// Rotation around the X axis in degrees.
  static const PoseKey rotateX = PoseKey('rotateX');

  /// Rotation around the Y axis in degrees.
  static const PoseKey rotateY = PoseKey('rotateY');

  /// Rotation around the Z axis in degrees.
  static const PoseKey rotateZ = PoseKey('rotateZ');

  /// Uniform scale factor.
  static const PoseKey scale = PoseKey('scale');

  /// Horizontal scale factor.
  static const PoseKey scaleX = PoseKey('scaleX');

  /// Vertical scale factor.
  static const PoseKey scaleY = PoseKey('scaleY');

  /// Horizontal skew angle in degrees.
  static const PoseKey skewX = PoseKey('skewX');

  /// Vertical skew angle in degrees.
  static const PoseKey skewY = PoseKey('skewY');

  /// Opacity multiplier in `[0, 1]`.
  static const PoseKey opacity = PoseKey('opacity');

  /// Blur sigma in logical pixels.
  static const PoseKey blur = PoseKey('blur');

  /// Glow intensity.
  static const PoseKey glow = PoseKey('glow');

  /// Container width in logical pixels.
  static const PoseKey width = PoseKey('width');

  /// Container height in logical pixels.
  static const PoseKey height = PoseKey('height');

  /// Uniform corner radius in logical pixels.
  static const PoseKey radius = PoseKey('radius');

  /// Top-left corner radius in logical pixels.
  static const PoseKey radiusTL = PoseKey('radiusTL');

  /// Top-right corner radius in logical pixels.
  static const PoseKey radiusTR = PoseKey('radiusTR');

  /// Bottom-right corner radius in logical pixels.
  static const PoseKey radiusBR = PoseKey('radiusBR');

  /// Bottom-left corner radius in logical pixels.
  static const PoseKey radiusBL = PoseKey('radiusBL');

  /// Container morph interpolation progress in `[0, 1]`.
  static const PoseKey morphProgress = PoseKey('morphProgress');

  /// All 23 built-in pose key names.
  static const Set<String> standardKeys = {
    x,
    y,
    z,
    rotate,
    rotateX,
    rotateY,
    rotateZ,
    scale,
    scaleX,
    scaleY,
    skewX,
    skewY,
    opacity,
    blur,
    glow,
    width,
    height,
    radius,
    radiusTL,
    radiusTR,
    radiusBR,
    radiusBL,
    morphProgress,
  };

  /// Whether [key] is one of [standardKeys].
  static bool isStandard(String key) => standardKeys.contains(key);
}

/// Builds a [Pose] from typed optional standard properties and optional [custom] properties,
/// converting each non-null [num] to [double].
Pose pose({
  num? x,
  num? y,
  num? z,
  num? rotate,
  num? rotateX,
  num? rotateY,
  num? rotateZ,
  num? scale,
  num? scaleX,
  num? scaleY,
  num? skewX,
  num? skewY,
  num? opacity,
  num? blur,
  num? glow,
  num? width,
  num? height,
  num? radius,
  num? radiusTL,
  num? radiusTR,
  num? radiusBR,
  num? radiusBL,
  num? morphProgress,
  Map<String, num>? custom,
}) {
  final Pose out = {};
  if (x != null) out[PoseKey.x] = x.toDouble();
  if (y != null) out[PoseKey.y] = y.toDouble();
  if (z != null) out[PoseKey.z] = z.toDouble();
  if (rotate != null) out[PoseKey.rotate] = rotate.toDouble();
  if (rotateX != null) out[PoseKey.rotateX] = rotateX.toDouble();
  if (rotateY != null) out[PoseKey.rotateY] = rotateY.toDouble();
  if (rotateZ != null) out[PoseKey.rotateZ] = rotateZ.toDouble();
  if (scale != null) out[PoseKey.scale] = scale.toDouble();
  if (scaleX != null) out[PoseKey.scaleX] = scaleX.toDouble();
  if (scaleY != null) out[PoseKey.scaleY] = scaleY.toDouble();
  if (skewX != null) out[PoseKey.skewX] = skewX.toDouble();
  if (skewY != null) out[PoseKey.skewY] = skewY.toDouble();
  if (opacity != null) out[PoseKey.opacity] = opacity.toDouble();
  if (blur != null) out[PoseKey.blur] = blur.toDouble();
  if (glow != null) out[PoseKey.glow] = glow.toDouble();
  if (width != null) out[PoseKey.width] = width.toDouble();
  if (height != null) out[PoseKey.height] = height.toDouble();
  if (radius != null) out[PoseKey.radius] = radius.toDouble();
  if (radiusTL != null) out[PoseKey.radiusTL] = radiusTL.toDouble();
  if (radiusTR != null) out[PoseKey.radiusTR] = radiusTR.toDouble();
  if (radiusBR != null) out[PoseKey.radiusBR] = radiusBR.toDouble();
  if (radiusBL != null) out[PoseKey.radiusBL] = radiusBL.toDouble();
  if (morphProgress != null) {
    out[PoseKey.morphProgress] = morphProgress.toDouble();
  }
  if (custom != null) {
    for (final MapEntry(:key, :value) in custom.entries) {
      out[key] = value.toDouble();
    }
  }
  return out;
}

/// Typed read helper on [Pose].
extension PoseTypedRead on Pose {
  /// Returns the value for [key], falling back to its [identity] (`1` for scales and `opacity`,
  /// `0` elsewhere).
  double valueOf(PoseKey key) => this[key] ?? identity(key);
}

/// Returns a sorted list of keys in [pose] that are neither in [PoseKey.standardKeys] nor in
/// [allowed].
List<String> unknownPoseKeys(Pose pose, {Set<String> allowed = const {}}) {
  final unknown = <String>[
    for (final key in pose.keys)
      if (!PoseKey.isStandard(key) && !allowed.contains(key)) key,
  ];
  unknown.sort();
  return unknown;
}

int _editDistance(String a, String b) {
  final m = a.length;
  final n = b.length;
  if (m == 0) return n;
  if (n == 0) return m;
  final d = List<List<int>>.generate(m + 1, (_) => List<int>.filled(n + 1, 0));
  for (var i = 0; i <= m; i++) {
    d[i][0] = i;
  }
  for (var j = 0; j <= n; j++) {
    d[0][j] = j;
  }
  for (var i = 1; i <= m; i++) {
    for (var j = 1; j <= n; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      var best = math.min(
        math.min(d[i - 1][j] + 1, d[i][j - 1] + 1),
        d[i - 1][j - 1] + cost,
      );
      if (i > 1 &&
          j > 1 &&
          a.codeUnitAt(i - 1) == b.codeUnitAt(j - 2) &&
          a.codeUnitAt(i - 2) == b.codeUnitAt(j - 1)) {
        best = math.min(best, d[i - 2][j - 2] + 1);
      }
      d[i][j] = best;
    }
  }
  return d[m][n];
}

/// Returns the closest key in [PoseKey.standardKeys] within edit distance 2 of [key], or `null`
/// if none is close enough (or if [key] is empty or already standard).
String? suggestPoseKey(String key) {
  if (key.isEmpty || PoseKey.isStandard(key)) return null;
  String? bestKey;
  var bestDist = 3;
  for (final candidate in PoseKey.standardKeys) {
    final dist = _editDistance(key, candidate);
    if (dist < bestDist) {
      bestDist = dist;
      bestKey = candidate;
    }
  }
  return bestKey;
}

/// Opt-in debug callback invoked by [checkedPose] for each unknown pose key.
///
/// Null by default so custom painter keys never trigger false positives unless opted in.
void Function(String key, String? suggestion)? debugOnUnknownPoseKey;

/// Validates [values] against [PoseKey.standardKeys] and [allowed] in debug mode (inside an
/// `assert`) when [onUnknown] or [debugOnUnknownPoseKey] is non-null, and returns [values].
Pose checkedPose(
  Pose values, {
  Set<String> allowed = const {},
  void Function(String key, String? suggestion)? onUnknown,
}) {
  assert(() {
    final handler = onUnknown ?? debugOnUnknownPoseKey;
    if (handler != null) {
      for (final key in unknownPoseKeys(values, allowed: allowed)) {
        handler(key, suggestPoseKey(key));
      }
    }
    return true;
  }());
  return values;
}
