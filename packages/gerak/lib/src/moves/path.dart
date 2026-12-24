import 'dart:math' as math;

import '../core/types.dart';
import 'check.dart';
import 'math/ease.dart';
import 'math/numbers.dart';
import 'path/arc_length.dart';
import 'path/path_data.dart';

export 'path/path_data.dart' show Cubic;

const _headingSteps = 64;

/// The tangent's heading in degrees at [t] (down is 90 in y-down space); the chord's when the
/// tangent vanishes.
double _headingOf(Cubic c, double t) {
  final (dx, dy) = _slopeOf(c, t);
  final radians = dx == 0 && dy == 0
      ? math.atan2(c.y3 - c.y0, c.x3 - c.x0)
      : math.atan2(dy, dx);
  return radians * 180 / math.pi;
}

/// [heading] plus the whole turns that bring it within 180 degrees of [near].
double _nearestTurn(double heading, double near) =>
    heading + 360 * ((near - heading) / 360).roundToDouble();

(double, double) _pointOf(Cubic c, double t) {
  final u = 1 - t;
  final a = u * u * u;
  final b = 3 * u * u * t;
  final d = 3 * u * t * t;
  final e = t * t * t;
  return (
    a * c.x0 + b * c.x1 + d * c.x2 + e * c.x3,
    a * c.y0 + b * c.y1 + d * c.y2 + e * c.y3,
  );
}

(double, double) _slopeOf(Cubic c, double t) {
  final u = 1 - t;
  final a = 3 * u * u;
  final b = 6 * u * t;
  final d = 3 * t * t;
  return (
    a * (c.x1 - c.x0) + b * (c.x2 - c.x1) + d * (c.x3 - c.x2),
    a * (c.y1 - c.y0) + b * (c.y2 - c.y1) + d * (c.y3 - c.y2),
  );
}

/// A point and tangent heading (degrees, down is 90 in y-down space, never wrapping at ±180) along
/// a [MotionPath].
typedef PathSample = ({double x, double y, double heading});

/// A path of cubic Béziers with its arc-length table built once, passed to [along]. Named so it
/// does not clash with Flutter's own `Path`.
final class MotionPath {
  /// Total sampled length of the path in its own units.
  final double length;
  final List<Cubic> _segments;
  final ArcLength _arc;
  final List<double> _turns;

  MotionPath._(this._segments, this._arc, this._turns) : length = _arc.total;

  /// The cubic segments, in order.
  List<Cubic> get segments => List.unmodifiable(_segments);

  /// Point and heading at share [u] in [0, 1] of the path's length.
  PathSample sample(double u) {
    final (:segment, :t) = _arc.locate(clamp(u, 0, 1) * _arc.total);
    final cubic = _segments[segment];
    final (x, y) = _pointOf(cubic, t);
    final heading = _headingOf(cubic, t);
    final before =
        _turns[segment * (_headingSteps + 1) + (t * _headingSteps).floor()];
    return (x: x, y: y, heading: _nearestTurn(heading, before));
  }
}

/// Reads SVG path data (every command, absolute and relative, in one subpath) and builds the
/// arc-length table once for [along]. Throws a [RangeError] starting with `path:` for malformed
/// data, an empty path, or more than one subpath.
MotionPath path(String data) {
  final read = pathFrom(data);
  final error = read.error;
  if (error != null) throw RangeError('path: $error.');
  if (read.outlines.isEmpty) {
    throw RangeError('path: the path has no segments.');
  }
  if (read.outlines.length > 1) {
    throw RangeError('path: expected a single subpath.');
  }
  return pathOf(read.outlines.single);
}

/// Builds a [MotionPath] from cubic Béziers, as [path] does from SVG data. Throws a [RangeError]
/// starting with `path:` for no segments or a coordinate that is not finite.
MotionPath pathOf(List<Cubic> cubics) {
  final segments = List<Cubic>.of(cubics);
  if (segments.isEmpty) throw RangeError('path: the path has no segments.');
  for (final c in segments) {
    checkFinite('path', {
      'x0': c.x0,
      'y0': c.y0,
      'x1': c.x1,
      'y1': c.y1,
      'x2': c.x2,
      'y2': c.y2,
      'x3': c.x3,
      'y3': c.y3,
    });
  }
  final arc = arcLength(segments.length, (index, t) {
    final (x, y) = _pointOf(segments[index], t);
    return [x, y];
  });
  // Headings at even t in every segment, however short, unwrapped so they never step by 360 at ±180.
  final turns = <double>[];
  for (final cubic in segments) {
    for (var i = 0; i <= _headingSteps; i++) {
      final heading = _headingOf(cubic, i / _headingSteps);
      turns.add(turns.isEmpty ? heading : _nearestTurn(heading, turns.last));
    }
  }
  return MotionPath._(segments, arc, turns);
}

/// Parameters for [along].
final class AlongParams {
  /// The path to travel, built with [path] or [pathOf].
  final MotionPath path;

  /// How long it takes, in the run's time units; above 0.
  final double ms;

  /// Curve applied to progress; default `Eases.linear`.
  final Ease? ease;

  /// Whether to turn `rotate` by the heading change since the path's start; default false.
  final bool rotate;

  const AlongParams({
    required this.path,
    required this.ms,
    this.ease,
    this.rotate = false,
  });
}

/// Travels [AlongParams.path]'s shape from the element's current pose at even speed over `ms`,
/// optionally turning `rotate` by the heading change since the path's start.
final along = Move<AlongParams>(
  (t, start, params, _) {
    checkMs('along', params.ms);
    if (t >= params.ms + 1) return null;
    final u = (params.ease ?? Eases.linear)(clamp(t / params.ms, 0, 1));
    checkNumber('along', 'u', u);
    final first = params.path.sample(0);
    final here = params.path.sample(u);
    final Pose pose = {
      'x': (start.pose['x'] ?? 0) + (here.x - first.x),
      'y': (start.pose['y'] ?? 0) + (here.y - first.y),
    };
    if (params.rotate) {
      pose['rotate'] =
          (start.pose['rotate'] ?? 0) + (here.heading - first.heading);
    }
    return pose;
  },
  name: 'along',
  timing: (_, params) {
    checkMs('along', params.ms);
    return (lands: params.ms, settles: params.ms);
  },
);
