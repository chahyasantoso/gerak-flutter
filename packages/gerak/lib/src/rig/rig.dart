import 'dart:math' as math;

import '../core/types.dart';

const double _degToRad = math.pi / 180;
const double _radToDeg = 180 / math.pi;

/// One joint in a 2D chain: its name, optional parent joint name, length and rest angle in degrees.
final class Joint {
  /// The joint's name: its element's node name and the key of its own angle in the driver's pose.
  final String name;

  /// The joint this one hangs from, or null to start at the driver.
  final String? parent;

  /// The bone's length, in px.
  final double length;

  /// The bone's angle at rest relative to its parent, in degrees.
  final double rest;
  const Joint({
    required this.name,
    this.parent,
    required this.length,
    required this.rest,
  });
}

/// Which way the elbow of a two-bone IK chain bends.
enum Bend { cw, ccw }

/// Where a two-bone IK chain reaches: a fixed point, or an element's pose read every frame.
sealed class IkTarget<N> {
  const IkTarget();

  /// A fixed point.
  const factory IkTarget.point(double x, double y) = IkPoint<N>;

  /// The x and y of [element]'s pose, each frame.
  const factory IkTarget.element(Element<N> element) = IkFollow<N>;
}

/// An IK target at a fixed point.
final class IkPoint<N> extends IkTarget<N> {
  /// The x the chain reaches, in px.
  final double x;

  /// The y the chain reaches, in px.
  final double y;
  const IkPoint(this.x, this.y);
}

/// An IK target that follows an element's pose.
final class IkFollow<N> extends IkTarget<N> {
  /// The element whose x and y the chain reaches for each frame.
  final Element<N> element;
  const IkFollow(this.element);
}

/// Two-bone inverse kinematics solving [upper] and [lower] toward [target].
final class TwoBoneIk<N> {
  /// The joint nearer the root, such as the upper arm.
  final String upper;

  /// Its child, whose end reaches the target.
  final String lower;

  /// Where the lower joint's end reaches.
  final IkTarget<N> target;

  /// Which way the middle joint bends.
  final Bend bend;
  const TwoBoneIk({
    required this.upper,
    required this.lower,
    required this.target,
    required this.bend,
  });
}

/// Joint chain definition and optional two-bone IK solver for [rig].
final class RigSpec<N> {
  /// The joints, each after its parent.
  final List<Joint> joints;

  /// Two-bone IK over two of the joints, or null for none.
  final TwoBoneIk<N>? ik;
  const RigSpec({required this.joints, this.ik});
}

double _clampUnit(double n) => n < -1 ? -1 : (n > 1 ? 1 : n);

double _hypot(double x, double y) => math.sqrt(x * x + y * y);

/// Builds a 2D joint chain of derived elements driven by [driver], optionally solving two chained
/// joints with two-bone IK from rest each frame.
///
/// A joint without a parent starts at the driver's x and y; a child starts at its parent's end.
/// Its angle is the parent's angle (or the driver's `rotate`), plus its `rest`, plus the driver's key
/// named after the joint. Throws a [RangeError] starting with `rig:` for an invalid spec.
Map<String, Element<N>> rig<N>(
  Engine<N> engine,
  Element<N> driver,
  RigSpec<N> spec,
  N Function(String joint) nodeOf,
) {
  final byName = <String, Joint>{};
  for (final joint in spec.joints) {
    if (byName.containsKey(joint.name)) {
      throw RangeError('rig: duplicate joint "${joint.name}"');
    }
    final parent = joint.parent;
    if (parent != null && !byName.containsKey(parent)) {
      throw RangeError(
        'rig: joint "${joint.name}" references unknown or later parent "$parent"',
      );
    }
    if (!joint.length.isFinite || joint.length < 0) {
      throw RangeError(
        'rig: joint "${joint.name}" length must be finite and at least 0, got ${joint.length}',
      );
    }
    if (!joint.rest.isFinite) {
      throw RangeError(
        'rig: joint "${joint.name}" rest must be finite, got ${joint.rest}',
      );
    }
    byName[joint.name] = joint;
  }

  final ik = spec.ik;
  var upperLength = 0.0;
  var lowerLength = 0.0;
  if (ik != null) {
    final upper = byName[ik.upper];
    final lower = byName[ik.lower];
    if (upper == null) {
      throw RangeError('rig: unknown IK upper joint "${ik.upper}"');
    }
    if (lower == null) {
      throw RangeError('rig: unknown IK lower joint "${ik.lower}"');
    }
    if (lower.parent != ik.upper) {
      throw RangeError(
        'rig: IK lower joint "${ik.lower}" must have "${ik.upper}" as its parent',
      );
    }
    upperLength = upper.length;
    lowerLength = lower.length;
  }

  final target = ik?.target;
  final targetEl = target is IkFollow<N> ? target.element : null;
  final targetPoint = target is IkPoint<N> ? target : null;

  final elements = <String, Element<N>>{};
  for (final joint in spec.joints) {
    final parentName = joint.parent;
    final parentEl = parentName == null ? null : elements[parentName];
    if (ik != null && joint.name == ik.upper) {
      final l1 = upperLength;
      final l2 = lowerLength;
      final bend = ik.bend;
      elements[joint.name] = engine.derive(
        nodeOf(joint.name),
        [driver, ?parentEl, ?targetEl],
        (poses) {
          final driverPose = poses[0];
          final parentPose = parentEl != null ? poses[1] : null;
          final targetPose = targetEl != null
              ? poses[parentEl != null ? 2 : 1]
              : null;
          final from = parentPose ?? driverPose;
          final sx = from['x'] ?? 0;
          final sy = from['y'] ?? 0;
          final parentDeg = from['rotate'] ?? 0;
          final tx = targetPose != null
              ? (targetPose['x'] ?? 0)
              : (targetPoint?.x ?? 0);
          final ty = targetPose != null
              ? (targetPose['y'] ?? 0)
              : (targetPoint?.y ?? 0);
          final dx = tx - sx;
          final dy = ty - sy;
          final d = _hypot(dx, dy);
          final base = d == 0
              ? (parentDeg + joint.rest) * _degToRad
              : math.atan2(dy, dx);
          var theta = base;
          if ((l1 - l2).abs() < d && d < l1 + l2) {
            final a = math.acos(
              _clampUnit((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)),
            );
            theta = bend == Bend.cw ? base - a : base + a;
          }
          return {
            'x': sx + l1 * math.cos(theta),
            'y': sy + l1 * math.sin(theta),
            'rotate': theta * _radToDeg,
          };
        },
      );
    } else if (ik != null && joint.name == ik.lower && parentEl != null) {
      final l1 = upperLength;
      final l2 = lowerLength;
      elements[joint.name] = engine.derive(
        nodeOf(joint.name),
        [driver, parentEl, ?targetEl],
        (poses) {
          final upperPose = poses[1];
          final targetPose = targetEl != null ? poses[2] : null;
          final ex = upperPose['x'] ?? 0;
          final ey = upperPose['y'] ?? 0;
          final upperRad = (upperPose['rotate'] ?? 0) * _degToRad;
          final sx = ex - l1 * math.cos(upperRad);
          final sy = ey - l1 * math.sin(upperRad);
          final tx = targetPose != null
              ? (targetPose['x'] ?? 0)
              : (targetPoint?.x ?? 0);
          final ty = targetPose != null
              ? (targetPose['y'] ?? 0)
              : (targetPoint?.y ?? 0);
          final dx = tx - sx;
          final dy = ty - sy;
          final d = _hypot(dx, dy);
          final double theta;
          if ((l1 - l2).abs() < d && d < l1 + l2) {
            theta = math.atan2(ty - ey, tx - ex);
          } else {
            theta = d == 0 ? upperRad : math.atan2(dy, dx);
          }
          return {
            'x': ex + l2 * math.cos(theta),
            'y': ey + l2 * math.sin(theta),
            'rotate': theta * _radToDeg,
          };
        },
      );
    } else {
      elements[joint.name] = engine.derive(
        nodeOf(joint.name),
        [driver, ?parentEl],
        (poses) {
          final driverPose = poses[0];
          final from = parentEl != null ? poses[1] : driverPose;
          final sx = from['x'] ?? 0;
          final sy = from['y'] ?? 0;
          final parentDeg = from['rotate'] ?? 0;
          final deg = parentDeg + joint.rest + (driverPose[joint.name] ?? 0);
          final rad = deg * _degToRad;
          return {
            'x': sx + joint.length * math.cos(rad),
            'y': sy + joint.length * math.sin(rad),
            'rotate': deg,
          };
        },
      );
    }
  }
  return Map.unmodifiable(elements);
}
