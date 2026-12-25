import '../core/compose.dart';
import '../core/types.dart';
import 'check.dart';
import 'math/ease.dart';
import 'math/numbers.dart';

/// One stop in a `keyframes` run: the pose reached at [at], eased from the previous stop.
final class Keyframe {
  /// Time of this stop in the run's units; finite, at least 0, and never below the previous stop.
  final double at;

  /// Target values reached at [at]; properties left out hold their previous value.
  final Pose to;

  /// Easing from the previous stop to this one; default `Eases.linear`.
  final Ease? ease;

  const Keyframe({required this.at, required this.to, this.ease});
}

/// How a smooth `keyframes` run ends: at rest, or keeping the last span's slope.
enum SmoothEnd { rest, moving }

/// Parameters for `keyframes`.
final class KeyframesParams {
  /// At least one stop: the pose `to` reached at `at` (run time units, never below the stop before),
  /// eased from the stop before with `ease`, default linear.
  final List<Keyframe> stops;

  /// Monotone cubic through each key's stops, ending at rest or moving. Cannot be combined with
  /// `stop.ease`.
  final SmoothEnd? smooth;

  const KeyframesParams({required this.stops, this.smooth});
}

typedef _Knot = ({double at, double value});

/// Validates stops and returns the last stop's time.
double _checkStops(List<Keyframe> stops) {
  if (stops.isEmpty) throw RangeError('keyframes: stops must not be empty.');
  double prevAt = 0;
  for (final stop in stops) {
    if (!stop.at.isFinite || stop.at < 0) {
      throw RangeError(
        'keyframes: stop.at must be a finite number at least 0.',
      );
    }
    if (stop.at < prevAt) {
      throw RangeError('keyframes: stop at ${stop.at} comes before $prevAt.');
    }
    checkFinite('keyframes', stop.to);
    prevAt = stop.at;
  }
  return stops.last.at;
}

/// Evaluates a monotone cubic Hermite spline through [knots] at [t].
double _sampleSmooth(List<_Knot> knots, double t, SmoothEnd end) {
  final n = knots.length;
  if (n == 0) return 0;
  final first = knots[0];
  final last = knots[n - 1];
  if (n == 1 || t <= first.at) return first.value;
  if (t >= last.at) return last.value;

  final d = <double>[
    for (var i = 0; i < n - 1; i++)
      (knots[i + 1].value - knots[i].value) / (knots[i + 1].at - knots[i].at),
  ];

  final endSlope = switch (end) {
    SmoothEnd.rest => 0.0,
    SmoothEnd.moving => d[n - 2],
  };

  final m = <double>[0];
  for (var i = 1; i < n - 1; i++) {
    final d0 = d[i - 1];
    final d1 = d[i];
    if (d0 * d1 <= 0) {
      m.add(0);
    } else {
      final h0 = knots[i].at - knots[i - 1].at;
      final h1 = knots[i + 1].at - knots[i].at;
      final w1 = 2 * h1 + h0;
      final w2 = h1 + 2 * h0;
      m.add((w1 + w2) / (w1 / d0 + w2 / d1));
    }
  }
  m.add(endSlope);

  var i = 0;
  while (i < n - 2) {
    if (t <= knots[i + 1].at) break;
    i++;
  }
  final a = knots[i];
  final b = knots[i + 1];
  final m0 = m[i];
  final m1 = m[i + 1];
  final h = b.at - a.at;
  final u = (t - a.at) / h;
  final u2 = u * u;
  final u3 = u2 * u;
  return (2 * u3 - 3 * u2 + 1) * a.value +
      (u3 - 2 * u2 + u) * h * m0 +
      (-2 * u3 + 3 * u2) * b.value +
      (u3 - u2) * h * m1;
}

/// Builds per-key knot lists for `smooth` and validates smooth-specific rules.
Map<String, List<_Knot>> _smoothKnots(List<Keyframe> stops, Pose startPose) {
  final byKey = <String, List<_Knot>>{};
  final atZero = <String>{};
  for (final stop in stops) {
    if (stop.ease != null) {
      throw RangeError('keyframes: smooth cannot be combined with stop.ease.');
    }
    for (final MapEntry(key: name, value: target) in stop.to.entries) {
      final knots = byKey.putIfAbsent(
        name,
        () => [(at: 0.0, value: startPose[name] ?? identity(name))],
      );
      if (stop.at == 0) {
        if (!atZero.add(name)) {
          throw RangeError(
            'keyframes: duplicate stop at 0 for "$name" with smooth.',
          );
        }
        knots[0] = (at: 0.0, value: target);
      } else {
        if (knots.last.at == stop.at) {
          throw RangeError(
            'keyframes: duplicate stop at ${stop.at} for "$name" with smooth.',
          );
        }
        knots.add((at: stop.at, value: target));
      }
    }
  }
  return byKey;
}

/// Eases through ordered `stops`, holding omitted properties, until `last.at + 1`, then null.
final keyframes = Move<KeyframesParams>(
  (t, start, params, _) {
    final stops = params.stops;
    final lastAt = _checkStops(stops);
    final smooth = params.smooth;
    if (smooth != null) {
      final byKey = _smoothKnots(stops, start.pose);
      if (t >= lastAt + 1) return null;
      return {
        for (final MapEntry(key: name, value: knots) in byKey.entries)
          name: _sampleSmooth(knots, t, smooth),
      };
    }
    if (t >= lastAt + 1) return null;

    final Pose pose = {};
    for (final stop in stops) {
      for (final name in stop.to.keys) {
        if (!pose.containsKey(name)) {
          pose[name] = start.pose[name] ?? identity(name);
        }
      }
    }

    double prevAt = 0;
    for (final stop in stops) {
      final u = t >= stop.at
          ? 1.0
          : t <= prevAt
          ? 0.0
          : (t - prevAt) / (stop.at - prevAt);
      if (u == 1) {
        pose.addAll(stop.to);
      } else if (u > 0) {
        final eased = (stop.ease ?? Eases.linear)(u);
        for (final MapEntry(key: name, value: target) in stop.to.entries) {
          pose[name] = mix(pose[name] ?? target, target, eased);
        }
      }
      prevAt = stop.at;
    }
    return pose;
  },
  name: 'keyframes',
  timing: (_, params) {
    final end = _checkStops(params.stops);
    return (lands: end, settles: end);
  },
);
