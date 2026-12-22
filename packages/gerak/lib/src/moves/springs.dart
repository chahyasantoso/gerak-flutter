import 'dart:math' as math;

import '../core/compose.dart';
import '../core/types.dart';
import 'check.dart';
import 'math/numbers.dart';
import 'math/spring.dart';

/// Where each named property goes, sprung there from where it is and as fast as it is moving.
///
/// A unit-mass spring. It rings when [damping] is below `2 * sqrt(stiffness)`; the defaults, 170 and
/// 26, sit just under that: no visible ring, settled to the eye in about half a second.
final class SpringToParams {
  /// Where each named property goes.
  final Pose to;

  /// Reusable spring options token; overridden individually by explicit [stiffness] or [damping].
  final SpringOptions? spring;

  /// Pull towards the target per second squared, per unit away; above 0. Default 170.
  final double? stiffness;

  /// Drag on the speed per second; above 0. Default 26.
  final double? damping;

  /// Optional per-property modulus period above `0` (for example `{'rotate': 360}`) so each listed
  /// key takes the shortest path to its target modulo that period.
  final Map<String, double>? wrap;

  /// Creates parameters for [springTo] targeting [to], tuned by [spring] or explicit [stiffness] and [damping].
  const SpringToParams({
    required this.to,
    this.spring,
    this.stiffness,
    this.damping,
    this.wrap,
  });
}

/// Parameters for [kick].
final class KickParams {
  /// Units per second added to each property's speed; the spring brings it back to its rest.
  final Pose speed;

  /// Where a kicked property settles. Default: its identity in an `add` lane, where it began in a
  /// `replace` lane. Keys not in [speed] are ignored.
  final Pose? rest;

  /// Reusable spring options token; overridden individually by explicit [stiffness] or [damping].
  final SpringOptions? spring;

  /// Pull towards the rest per second squared, per unit away; above 0. Default 170.
  final double? stiffness;

  /// Drag on the speed per second; above 0. Default 26.
  final double? damping;

  /// Creates parameters for [kick] adding [speed] toward [rest], tuned by [spring] or explicit [stiffness] and [damping].
  const KickParams({
    required this.speed,
    this.rest,
    this.spring,
    this.stiffness,
    this.damping,
  });
}

/// Parameters for [shift].
final class ShiftParams {
  /// Offset in px added to `x` at the start, then sprung back to 0.
  final double? x;

  /// Offset in px added to `y` at the start, then sprung back to 0.
  final double? y;

  /// Reusable spring options token; overridden individually by explicit [stiffness] or [damping].
  final SpringOptions? spring;

  /// Pull back to 0 per second squared, per unit away; above 0. Default 170.
  final double? stiffness;

  /// Drag on the speed per second; above 0. Default 26.
  final double? damping;

  /// Creates parameters for [shift] offsetting [x] and [y], tuned by [spring] or explicit [stiffness] and [damping].
  const ShiftParams({
    this.x,
    this.y,
    this.spring,
    this.stiffness,
    this.damping,
  });
}

SpringOptions _optionsOf(
  String name,
  SpringOptions? spring,
  double? stiffness,
  double? damping,
  Pose targets,
) {
  final options = SpringOptions(
    stiffness: stiffness ?? spring?.stiffness ?? springStiffness,
    damping: damping ?? spring?.damping ?? springDamping,
  );
  checkFinite(name, {
    ...targets,
    'stiffness': options.stiffness,
    'damping': options.damping,
  });
  if (!(options.stiffness > 0) || !(options.damping > 0)) {
    throw RangeError('$name: stiffness and damping must be above 0.');
  }
  return options;
}

double _springEnd(Pose from, Pose speed, Pose to, SpringOptions options) {
  double end = 0;
  for (final MapEntry(key: name, value: target) in to.entries) {
    final offset = (from[name] ?? identity(name)) - target;
    end = math.max(end, springLanding(offset, speed[name] ?? 0, options));
  }
  return end;
}

MoveTiming _springTiming(
  Pose from,
  Pose speed,
  Pose to,
  SpringOptions options,
) {
  final end = _springEnd(from, speed, to, options);
  final settles = end == 0 ? 0.0 : math.min(end, options.settlesIn);
  return (lands: end, settles: settles);
}

/// Each property springs from [from] at [speed] to [to]; it lands on [to] exactly once its motion
/// is below a ten-thousandth of its size, holds there 1 ms, and then returns null.
Pose? _settle(double t, Pose from, Pose speed, Pose to, SpringOptions options) {
  final end = _springEnd(from, speed, to, options);
  if (t >= end + 1) return null;
  if (t >= end) return Pose.of(to);
  final Pose pose = {};
  for (final MapEntry(key: name, value: target) in to.entries) {
    final offset = (from[name] ?? identity(name)) - target;
    pose[name] =
        target + spring(offset, speed[name] ?? 0, t / 1000, options).offset;
  }
  return pose;
}

/// Where a kick with no `rest` settles: an `add` lane's neutral, or where a `replace` lane's key began.
double _kickRest(LaneMode mode, String name, double began) {
  switch (mode) {
    case LaneMode.add:
      return identity(name);
    case LaneMode.replace:
      return began;
  }
}

({SpringOptions options, Pose to}) _resolveSpringTo(
  Start start,
  SpringToParams params,
) {
  final options = _optionsOf(
    'springTo',
    params.spring,
    params.stiffness,
    params.damping,
    params.to,
  );
  final wrapPeriods = params.wrap;
  final Pose resolvedTo;
  if (wrapPeriods == null) {
    resolvedTo = params.to;
  } else {
    for (final MapEntry(:key, :value) in wrapPeriods.entries) {
      if (!(value.isFinite && value > 0)) {
        throw RangeError(
          'springTo: wrap[$key] must be a finite number above 0.',
        );
      }
    }
    resolvedTo = {
      for (final MapEntry(:key, :value) in params.to.entries)
        key: wrapPeriods[key] != null
            ? shortestTarget(
                start.pose[key] ?? identity(key),
                value,
                wrapPeriods[key]!,
              )
            : value,
    };
  }
  return (options: options, to: resolvedTo);
}

({Pose from, Pose speed, Pose to, SpringOptions options}) _resolveKick(
  Start start,
  KickParams params,
) {
  final Pose speed = {};
  final Pose from = {};
  final Pose to = {};
  for (final MapEntry(key: name, value: added) in params.speed.entries) {
    final began = start.pose[name] ?? identity(name);
    speed[name] = (start.speed[name] ?? 0) + added;
    from[name] = began;
    to[name] = params.rest?[name] ?? _kickRest(start.mode, name, began);
  }
  final options = _optionsOf(
    'kick',
    params.spring,
    params.stiffness,
    params.damping,
    params.speed,
  );
  checkFinite('kick', to);
  return (from: from, speed: speed, to: to, options: options);
}

({Pose from, Pose to, SpringOptions options}) _resolveShift(
  Start start,
  ShiftParams params,
) {
  final Pose from = {};
  final Pose to = {};
  final Pose targets = {};
  final x = params.x;
  if (x != null) {
    targets['x'] = x;
    from['x'] = (start.pose['x'] ?? 0) + x;
    to['x'] = 0;
  }
  final y = params.y;
  if (y != null) {
    targets['y'] = y;
    from['y'] = (start.pose['y'] ?? 0) + y;
    to['y'] = 0;
  }
  final options = _optionsOf(
    'shift',
    params.spring,
    params.stiffness,
    params.damping,
    targets,
  );
  return (from: from, to: to, options: options);
}

/// Springs each property of `to` there, from where it is and as fast as it is moving.
///
/// Under reduced motion (`start.calm`), snaps directly to `to` without writing `opacity`.
final springTo = Move<SpringToParams>(
  (t, start, params, _) {
    final (:options, :to) = _resolveSpringTo(start, params);
    if (start.calm) return t >= 1 ? null : Pose.of(to);
    return _settle(t, start.pose, start.speed, to, options);
  },
  name: 'springTo',
  timing: (start, params) {
    final (:options, :to) = _resolveSpringTo(start, params);
    if (start.calm) return const (lands: 0, settles: 0);
    return _springTiming(start.pose, start.speed, to, options);
  },
);

/// Adds `speed` to each named property's speed and springs it to `rest`: its identity in an `add`
/// lane, where it began in a `replace` lane. A knock that rings and settles.
///
/// Under reduced motion (`start.calm`), ends immediately without moving.
final kick = Move<KickParams>(
  (t, start, params, _) {
    final (:from, :speed, :to, :options) = _resolveKick(start, params);
    if (start.calm) return null;
    return _settle(t, from, speed, to, options);
  },
  name: 'kick',
  timing: (start, params) {
    final (:from, :speed, :to, :options) = _resolveKick(start, params);
    if (start.calm) return const (lands: 0, settles: 0);
    return _springTiming(from, speed, to, options);
  },
);

/// Adds `x` and `y` at the start and springs each back to 0, keeping the speed it had.
///
/// Under reduced motion (`start.calm`), snaps the shifted keys straight to 0.
final shift = Move<ShiftParams>(
  (t, start, params, _) {
    final (:from, :to, :options) = _resolveShift(start, params);
    if (start.calm) return t >= 1 ? null : to;
    return _settle(t, from, start.speed, to, options);
  },
  name: 'shift',
  timing: (start, params) {
    final (:from, :to, :options) = _resolveShift(start, params);
    if (start.calm) return const (lands: 0, settles: 0);
    return _springTiming(from, start.speed, to, options);
  },
);
