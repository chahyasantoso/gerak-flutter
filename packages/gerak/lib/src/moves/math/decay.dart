import 'dart:math' as math;

/// Standard iOS-style exponential deceleration rate per millisecond (`0.998`).
const double decayRateNormal = 0.998;

/// Faster deceleration rate per millisecond (`0.99`), suited to crisp lists and compact scrolls.
const double decayRateFast = 0.99;

/// Speed cutoff in units per second below which exponential decay is treated as settled.
const double decayRestSpeed = 0.5;

void _checkFinite(double value, String name) {
  if (!value.isFinite) {
    throw RangeError.value(value, name, 'Must be a finite number.');
  }
}

void _checkRate(double rate) {
  if (!(rate.isFinite && rate > 0 && rate < 1)) {
    throw RangeError.value(
      rate,
      'rate',
      'Must be a finite number strictly between 0 and 1.',
    );
  }
}

void _checkMs(double ms) {
  if (!(ms.isFinite && ms >= 0)) {
    throw RangeError.value(
      ms,
      'ms',
      'Must be a finite number greater than or equal to 0.',
    );
  }
}

void _checkRestSpeed(double restSpeed) {
  if (!(restSpeed.isFinite && restSpeed > 0)) {
    throw RangeError.value(
      restSpeed,
      'restSpeed',
      'Must be a finite number above 0.',
    );
  }
}

double _kSec(double rate) => -1000 * math.log(rate);

/// Asymptotic resting position of an exponential decay starting at [from] with initial [speed]
/// (in units per second) and per-millisecond deceleration [rate] in `(0, 1)`.
///
/// Throws a [RangeError] if [from] or [speed] is not finite, or if [rate] is not finite and
/// strictly between `0` and `1`.
double projectedEnd({
  required double from,
  required double speed,
  double rate = decayRateNormal,
}) {
  _checkFinite(from, 'from');
  _checkFinite(speed, 'speed');
  _checkRate(rate);
  return from + speed / _kSec(rate);
}

/// Position of an exponential decay at [ms] milliseconds after starting at [from] with initial
/// [speed] (in units per second) and per-millisecond deceleration [rate] in `(0, 1)`.
///
/// Returns [from] exactly when `ms == 0`.
///
/// Throws a [RangeError] if [from] or [speed] is not finite, if [ms] is not finite or negative,
/// or if [rate] is not finite and strictly between `0` and `1`.
double decayPosition({
  required double from,
  required double speed,
  required double ms,
  double rate = decayRateNormal,
}) {
  _checkFinite(from, 'from');
  _checkFinite(speed, 'speed');
  _checkMs(ms);
  _checkRate(rate);
  if (ms == 0) return from;
  return from + (speed / _kSec(rate)) * (1 - math.pow(rate, ms).toDouble());
}

/// Instantaneous velocity in units per second at [ms] milliseconds into an exponential decay with
/// initial [speed] and per-millisecond deceleration [rate] in `(0, 1)`.
///
/// Throws a [RangeError] if [speed] is not finite, if [ms] is not finite or negative, or if [rate]
/// is not finite and strictly between `0` and `1`.
double decaySpeed({
  required double speed,
  required double ms,
  double rate = decayRateNormal,
}) {
  _checkFinite(speed, 'speed');
  _checkMs(ms);
  _checkRate(rate);
  if (ms == 0) return speed;
  return speed * math.pow(rate, ms).toDouble();
}

/// Duration in milliseconds until an exponential decay starting at [speed] (in units per second)
/// slows to [restSpeed] (in units per second) under per-millisecond deceleration [rate] in `(0, 1)`.
///
/// Returns `0.0` when `speed.abs() <= restSpeed`.
///
/// Throws a [RangeError] if [speed] is not finite, if [rate] is not finite and strictly between
/// `0` and `1`, or if [restSpeed] is not finite and above `0`.
double decayDuration(
  double speed, {
  double rate = decayRateNormal,
  double restSpeed = decayRestSpeed,
}) {
  _checkFinite(speed, 'speed');
  _checkRate(rate);
  _checkRestSpeed(restSpeed);
  final absSpeed = speed.abs();
  if (absSpeed <= restSpeed) return 0.0;
  return math.log(restSpeed / absSpeed) / math.log(rate);
}

/// Returns the point in [points] closest to [projected].
///
/// Ties break deterministically in favor of the earliest point in [points].
///
/// Throws a [RangeError] if [projected] or any entry in [points] is not finite, and an
/// [ArgumentError] if [points] is empty.
double nearestPoint(double projected, List<double> points) {
  _checkFinite(projected, 'projected');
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
  var best = points[0];
  var bestDist = (best - projected).abs();
  for (var i = 1; i < points.length; i++) {
    final candidate = points[i];
    final dist = (candidate - projected).abs();
    if (dist < bestDist) {
      best = candidate;
      bestDist = dist;
    }
  }
  return best;
}
