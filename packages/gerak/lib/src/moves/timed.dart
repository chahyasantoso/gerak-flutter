import 'dart:math' as math;

import '../core/compose.dart';
import '../core/types.dart';
import 'check.dart';
import 'math/ease.dart';
import 'math/numbers.dart';

/// Parameters for [easeTo].
final class EaseToParams {
  /// Where each named property goes.
  final Pose to;

  /// How long it takes, in ms; above 0.
  final double ms;

  /// A curve from [Eases], [backEase], [springEase] or [cubicBezier], or any (u) => number; default
  /// `Eases.cubicInOut`.
  final Ease? ease;

  /// Optional per-property modulus period above `0` (for example `{'rotate': 360}`) so each listed
  /// key takes the shortest path to its target modulo that period.
  final Map<String, double>? wrap;

  /// How long the way is that takes [ms], for each property that counts, such as `{'x': 200}`: a
  /// shorter way takes less time and a longer one more. Of several, the one with the largest share
  /// left to go decides. Left out, every way takes [ms].
  final Map<String, double>? distance;

  /// Creates parameters for [easeTo] targeting [to] over [ms] milliseconds.
  const EaseToParams({
    required this.to,
    required this.ms,
    this.ease,
    this.wrap,
    this.distance,
  });
}

/// Parameters for [arc].
final class ArcParams {
  /// Where each named property goes; a `y` left out stays where it is, but the path still lifts.
  final Pose to;

  /// How long it takes, in ms; above 0.
  final double ms;

  /// How far the path's middle sits off the straight line toward negative `y`, in `y`'s units.
  final double height;

  const ArcParams({required this.to, required this.ms, required this.height});
}

/// Parameters for [throwOut].
final class ThrowOutParams {
  /// Speed added to the element's own in x, in px per second.
  final double vx;

  /// Speed added to the element's own in y, in px per second; up is negative.
  final double vy;

  /// How long the throw lasts, in ms; above 0.
  final double ms;

  /// Pull down in px per second squared; default 1200.
  final double? gravity;

  /// Turn in degrees per second, added to the element's own; default none.
  final double? spin;

  /// Whether opacity falls to 0 over the throw; default true.
  final bool fade;

  const ThrowOutParams({
    required this.vx,
    required this.vy,
    required this.ms,
    this.gravity,
    this.spin,
    this.fade = true,
  });
}

/// The share of the move done at [t], or null once it has held its end for 1 ms.
double? _shareAt(double t, double ms) =>
    t >= ms + 1 ? null : clamp(t / ms, 0, 1);

({Pose to, double ms}) _resolveEaseTo(Start start, EaseToParams params) {
  checkMs('easeTo', params.ms);
  checkFinite('easeTo', params.to);
  final from = start.pose;
  final wrapPeriods = params.wrap;
  Pose resolvedTo = params.to;
  if (wrapPeriods != null) {
    for (final MapEntry(:key, :value) in wrapPeriods.entries) {
      if (!(value.isFinite && value > 0)) {
        throw RangeError('easeTo: wrap[$key] must be a finite number above 0.');
      }
    }
    resolvedTo = {
      for (final MapEntry(:key, :value) in params.to.entries)
        key: wrapPeriods[key] != null
            ? shortestTarget(
                from[key] ?? identity(key),
                value,
                wrapPeriods[key]!,
              )
            : value,
    };
  }
  var ms = params.ms;
  final distances = params.distance;
  if (distances != null) {
    double? maxShare;
    for (final MapEntry(:key, :value) in distances.entries) {
      if (!(value.isFinite && value > 0)) {
        throw RangeError(
          'easeTo: distance[$key] must be a finite number above 0.',
        );
      }
      final target = resolvedTo[key];
      if (target == null) continue;
      final share = (target - (from[key] ?? identity(key))).abs() / value;
      maxShare = maxShare == null ? share : math.max(maxShare, share);
    }
    if (maxShare != null) ms = math.max(params.ms * maxShare, 1);
  }
  return (to: resolvedTo, ms: ms);
}

void _validateArc(ArcParams params) {
  checkMs('arc', params.ms);
  checkFinite('arc', params.to);
  checkNumber('arc', 'height', params.height);
}

({double gravity, double spin}) _validateThrowOut(ThrowOutParams params) {
  checkMs('throwOut', params.ms);
  final gravity = params.gravity ?? 1200;
  final spin = params.spin ?? 0;
  checkNumber('throwOut', 'vx', params.vx);
  checkNumber('throwOut', 'vy', params.vy);
  checkNumber('throwOut', 'gravity', gravity);
  checkNumber('throwOut', 'spin', spin);
  return (gravity: gravity, spin: spin);
}

/// Places each property of the pose there at once and ends: what `element.set` does, but it takes an
/// `at`, for a jump that comes later.
final jumpTo = Move<Pose>(
  (t, _, pose, _) {
    checkFinite('jumpTo', pose);
    return t <= 0 ? pose : null;
  },
  name: 'jumpTo',
  cuts: true,
  timing: (_, _) => const (lands: 0, settles: 0),
);

/// Eases each property of `to` there over `ms`, from where it is; it sets its own speed.
final easeTo = Move<EaseToParams>(
  (t, start, params, _) {
    final (:to, :ms) = _resolveEaseTo(start, params);
    final from = start.pose;
    final u = _shareAt(t, ms);
    if (u == null) return null;
    if (u == 1) return Pose.of(to);
    final eased = (params.ease ?? Eases.cubicInOut)(u);
    final Pose pose = {};
    to.forEach((name, target) {
      pose[name] = mix(from[name] ?? identity(name), target, eased);
    });
    return pose;
  },
  name: 'easeTo',
  timing: (start, params) {
    final (:ms, to: _) = _resolveEaseTo(start, params);
    return (lands: ms, settles: ms);
  },
);

/// Travels to `to` over `ms` along a path lifted by `height`, leaving at the speed it had and arriving
/// at rest. It always moves `y`, so it takes `y` over even when `to` has none.
///
/// Under reduced motion (`start.calm`), snaps directly to the target pose without writing `opacity`.
final arc = Move<ArcParams>(
  (t, start, params, _) {
    _validateArc(params);
    if (start.calm) {
      if (t >= 1) return null;
      return {...params.to, 'y': params.to['y'] ?? start.pose['y'] ?? 0};
    }
    final u = _shareAt(t, params.ms);
    if (u == null) return null;
    if (u == 1) {
      return {...params.to, 'y': params.to['y'] ?? start.pose['y'] ?? 0};
    }
    final seconds = params.ms / 1000;
    final u2 = u * u;
    final u3 = u2 * u;
    final h00 = 2 * u3 - 3 * u2 + 1;
    final h10 = u3 - 2 * u2 + u;
    final h01 = -2 * u3 + 3 * u2;
    final Pose pose = {};
    final names = {...params.to.keys, 'y'};
    for (final name in names) {
      final from = start.pose[name] ?? identity(name);
      final target = params.to[name] ?? from;
      pose[name] =
          h00 * from + h10 * seconds * (start.speed[name] ?? 0) + h01 * target;
    }
    pose['y'] =
        (pose['y'] ?? 0) - params.height * 16 * u * u * (1 - u) * (1 - u);
    return pose;
  },
  name: 'arc',
  timing: (start, params) {
    _validateArc(params);
    return start.calm
        ? const (lands: 0, settles: 0)
        : (lands: params.ms, settles: params.ms);
  },
);

/// Flies off from where it is with its own speed plus `vx`, `vy`, falling under gravity, turning by
/// `spin` and fading out, over `ms`: an exit for `removeWith`.
final throwOut = Move<ThrowOutParams>(
  (t, start, params, _) {
    final (:gravity, :spin) = _validateThrowOut(params);
    final u = _shareAt(t, params.ms);
    if (u == null) return null;
    final s = (u * params.ms) / 1000;
    final Pose pose = {
      'x': (start.pose['x'] ?? 0) + ((start.speed['x'] ?? 0) + params.vx) * s,
      'y':
          (start.pose['y'] ?? 0) +
          ((start.speed['y'] ?? 0) + params.vy) * s +
          0.5 * gravity * s * s,
    };
    if (params.spin != null) {
      pose['rotate'] =
          (start.pose['rotate'] ?? 0) +
          ((start.speed['rotate'] ?? 0) + spin) * s;
    }
    if (params.fade) pose['opacity'] = (start.pose['opacity'] ?? 1) * (1 - u);
    return pose;
  },
  name: 'throwOut',
  timing: (_, params) {
    _validateThrowOut(params);
    return (lands: params.ms, settles: params.ms);
  },
);
