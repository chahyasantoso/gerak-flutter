import 'dart:math' as math;

import '../core/compose.dart';
import '../core/types.dart';
import 'check.dart';
import 'math/decay.dart';
import 'math/numbers.dart';
import 'math/spring.dart';

/// Parameters for [decay], which coasts each property in [keys] to a stop using exponential drag.
final class DecayParams {
  /// Property names to coast; must not be empty.
  final List<String> keys;

  /// Per-millisecond deceleration rate in `(0, 1)`. Defaults to [decayRateNormal].
  final double rate;

  /// Speed cutoff in units per second at which the coast finishes. Defaults to [decayRestSpeed].
  final double restSpeed;

  /// Optional per-key initial speed override in units per second; defaults to `start.speed[key] ?? 0`.
  final Pose? speed;

  /// Creates parameters for [decay] over [keys].
  const DecayParams({
    required this.keys,
    this.rate = decayRateNormal,
    this.restSpeed = decayRestSpeed,
    this.speed,
  });
}

void _validateDecay(DecayParams params) {
  if (params.keys.isEmpty) {
    throw ArgumentError.value(
      params.keys,
      'keys',
      'decay: keys must not be empty.',
    );
  }
  if (!(params.rate.isFinite && params.rate > 0 && params.rate < 1)) {
    throw RangeError(
      'decay: rate must be a finite number strictly between 0 and 1.',
    );
  }
  if (!(params.restSpeed.isFinite && params.restSpeed > 0)) {
    throw RangeError('decay: restSpeed must be a finite number above 0.');
  }
  final speedOverride = params.speed;
  if (speedOverride != null) {
    checkFinite('decay', speedOverride);
  }
}

double _decayEnd(Start start, DecayParams params) {
  final speedOverride = params.speed;
  double end = 0;
  for (final k in params.keys) {
    final v0 = speedOverride?[k] ?? start.speed[k] ?? 0;
    checkNumber('decay', k, v0);
    end = math.max(
      end,
      decayDuration(v0, rate: params.rate, restSpeed: params.restSpeed),
    );
  }
  return end;
}

/// Coasts each property in `params.keys` from its starting pose and speed until velocity reaches
/// `params.restSpeed`, holds the final position for 1 ms, and then ends.
///
/// Under reduced motion (`start.calm`), stops immediately in place without coasting or writing
/// `opacity`.
final decay = Move<DecayParams>(
  (t, start, params, _) {
    _validateDecay(params);
    if (start.calm) {
      return t >= 1
          ? null
          : {for (final k in params.keys) k: start.pose[k] ?? identity(k)};
    }
    final speedOverride = params.speed;
    final end = _decayEnd(start, params);
    if (t >= end + 1) return null;
    final ms = t >= end ? end : (t <= 0 ? 0.0 : t);
    final Pose pose = {};
    for (final k in params.keys) {
      final from = start.pose[k] ?? identity(k);
      final v0 = speedOverride?[k] ?? start.speed[k] ?? 0;
      pose[k] = decayPosition(from: from, speed: v0, ms: ms, rate: params.rate);
    }
    return pose;
  },
  name: 'decay',
  timing: (start, params) {
    _validateDecay(params);
    if (start.calm) return const (lands: 0, settles: 0);
    final end = _decayEnd(start, params);
    return (lands: end, settles: end);
  },
);

/// Target selection strategy for [snapTo] and [resolveSnapTarget].
sealed class SnapTarget {
  /// Base constructor for [SnapTarget] variants.
  const SnapTarget();
}

/// Snaps to the closest value in a fixed list of candidate [points].
final class SnapPoints extends SnapTarget {
  /// Candidate snap positions; must be non-empty and contain only finite numbers.
  final List<double> points;

  /// Creates a [SnapTarget] that picks the nearest point from [points].
  const SnapPoints(this.points);
}

/// Snaps using a custom [snap] function evaluated on the projected coast landing position.
final class SnapRule extends SnapTarget {
  /// Pure function mapping a projected landing position to a finite snap target.
  final double Function(double projected) snap;

  /// Creates a [SnapTarget] resolved by [snap].
  const SnapRule(this.snap);
}

/// Resolves [target] for a [projected] landing position, optionally wrapping around [wrap].
///
/// When [wrap] is provided, it must be finite and above `0`:
/// - For [SnapPoints], each candidate is mapped via [shortestTarget] relative to [projected] and
///   the closest wrapped candidate is returned (ties break to the earliest point).
/// - For [SnapRule], the rule's chosen target is mapped via [shortestTarget] relative to
///   [projected].
///
/// Throws a [RangeError] on non-finite values or invalid [wrap], and an [ArgumentError] if
/// [SnapPoints.points] is empty.
double resolveSnapTarget(SnapTarget target, double projected, {double? wrap}) {
  if (!projected.isFinite) {
    throw RangeError.value(projected, 'projected', 'Must be a finite number.');
  }
  if (wrap != null && !(wrap.isFinite && wrap > 0)) {
    throw RangeError.value(wrap, 'wrap', 'Must be a finite number above 0.');
  }
  switch (target) {
    case SnapPoints(:final points):
      if (wrap == null) {
        return nearestPoint(projected, points);
      }
      if (points.isEmpty) {
        throw ArgumentError.value(points, 'points', 'Must not be empty.');
      }
      for (var i = 0; i < points.length; i++) {
        if (!points[i].isFinite) {
          throw RangeError.value(
            points[i],
            'points[$i]',
            'Must be a finite number.',
          );
        }
      }
      var best = shortestTarget(projected, points[0], wrap);
      var bestDist = (best - projected).abs();
      for (var i = 1; i < points.length; i++) {
        final candidate = shortestTarget(projected, points[i], wrap);
        final dist = (candidate - projected).abs();
        if (dist < bestDist) {
          best = candidate;
          bestDist = dist;
        }
      }
      return best;
    case SnapRule(:final snap):
      final chosen = snap(projected);
      if (!chosen.isFinite) {
        throw RangeError.value(chosen, 'snap', 'Must return a finite number.');
      }
      return wrap != null ? shortestTarget(projected, chosen, wrap) : chosen;
  }
}

SnapTarget _buildSnapTarget({
  List<double>? points,
  double Function(double projected)? snap,
  SnapTarget? target,
}) {
  final provided =
      (points != null ? 1 : 0) +
      (snap != null ? 1 : 0) +
      (target != null ? 1 : 0);
  if (provided != 1) {
    throw ArgumentError(
      'SnapToParams: provide exactly one of points, snap, or target.',
    );
  }
  if (target != null) return target;
  if (points != null) return SnapPoints(points);
  return SnapRule(snap!);
}

/// Parameters for [snapTo], which projects a fling landing with [rate], resolves a snap target,
/// and springs [key] there while preserving momentum.
final class SnapToParams {
  /// Property name to snap.
  final String key;

  /// Strategy used to pick the final goal from the projected coast landing.
  final SnapTarget target;

  /// Per-millisecond deceleration rate in `(0, 1)` used to project the coast landing.
  final double rate;

  /// Optional initial speed override in units per second; defaults to `start.speed[key] ?? 0`.
  final double? speed;

  /// Reusable spring options token; overridden individually by explicit [stiffness] or [damping].
  final SpringOptions? spring;

  /// Pull towards the snap target per second squared, per unit away; above 0. Default 170.
  final double? stiffness;

  /// Drag on the speed per second; above 0. Default 26.
  final double? damping;

  /// Optional modulus period above `0` (for example `360` for dials) for shortest-turn snapping.
  final double? wrap;

  /// Creates parameters for [snapTo], requiring exactly one of [points], [snap], or [target].
  SnapToParams({
    required this.key,
    List<double>? points,
    double Function(double projected)? snap,
    SnapTarget? target,
    this.rate = decayRateNormal,
    this.speed,
    this.spring,
    this.stiffness,
    this.damping,
    this.wrap,
  }) : target = _buildSnapTarget(points: points, snap: snap, target: target);

  /// Compile-time constant constructor for [snapTo] using an explicit [SnapTarget].
  const SnapToParams.target({
    required this.key,
    required this.target,
    this.rate = decayRateNormal,
    this.speed,
    this.spring,
    this.stiffness,
    this.damping,
    this.wrap,
  });
}

({SpringOptions options, double from, double v0, double goal}) _resolveSnapTo(
  Start start,
  SnapToParams params,
) {
  final options = SpringOptions(
    stiffness: params.stiffness ?? params.spring?.stiffness ?? springStiffness,
    damping: params.damping ?? params.spring?.damping ?? springDamping,
  );
  checkNumber('snapTo', 'stiffness', options.stiffness);
  checkNumber('snapTo', 'damping', options.damping);
  if (!(options.stiffness > 0) || !(options.damping > 0)) {
    throw RangeError('snapTo: stiffness and damping must be above 0.');
  }
  if (!(params.rate.isFinite && params.rate > 0 && params.rate < 1)) {
    throw RangeError(
      'snapTo: rate must be a finite number strictly between 0 and 1.',
    );
  }
  final speedOverride = params.speed;
  if (speedOverride != null) {
    checkNumber('snapTo', 'speed', speedOverride);
  }
  final wrapPeriod = params.wrap;
  if (wrapPeriod != null && !(wrapPeriod.isFinite && wrapPeriod > 0)) {
    throw RangeError('snapTo: wrap must be a finite number above 0.');
  }
  final from = start.pose[params.key] ?? identity(params.key);
  final v0 = speedOverride ?? start.speed[params.key] ?? 0;
  checkNumber('snapTo', params.key, v0);
  final projected = projectedEnd(from: from, speed: v0, rate: params.rate);
  final goal = resolveSnapTarget(params.target, projected, wrap: wrapPeriod);
  return (options: options, from: from, v0: v0, goal: goal);
}

/// Projects where `params.key` would coast to rest, resolves `params.target` (with optional
/// `params.wrap`), and springs there from the starting pose and velocity.
///
/// Under reduced motion (`start.calm`), snaps directly to the resolved goal without writing
/// `opacity`.
final snapTo = Move<SnapToParams>(
  (t, start, params, _) {
    final (:options, :from, :v0, :goal) = _resolveSnapTo(start, params);
    if (start.calm) return t >= 1 ? null : {params.key: goal};
    final offset = from - goal;
    final end = springLanding(offset, v0, options);
    if (t >= end + 1) return null;
    if (t >= end) return {params.key: goal};
    return {params.key: goal + spring(offset, v0, t / 1000, options).offset};
  },
  name: 'snapTo',
  timing: (start, params) {
    final (:options, :from, :v0, :goal) = _resolveSnapTo(start, params);
    if (start.calm) return const (lands: 0, settles: 0);
    final end = springLanding(from - goal, v0, options);
    final settles = end == 0 ? 0.0 : math.min(end, options.settlesIn);
    return (lands: end, settles: settles);
  },
);
