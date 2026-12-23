import 'dart:math' as math;

/// [value] in `[min, max]`; NaN propagates.
double clamp(double value, double min, double max) =>
    value.isNaN ? value : math.max(min, math.min(max, value));

/// The number [share] of the way from [from] to [to].
double mix(double from, double to, double share) => from + (to - from) * share;

/// [t] wrapped into `[0, ms)`, so `0` and `k * ms` give the same bits.
double wrap(double t, double ms) => ((t % ms) + ms) % ms;

/// Elastic rubber-band clamping of [n] within `[min, max]`, softening overshoot past either edge
/// toward an asymptote [give] units beyond the bound using the iOS scroll resistance curve.
///
/// Inside `[min, max]`, returns [n] unchanged. Beyond either edge by distance `d >= 0`, returns:
/// - `min - (1 - 1 / (d * 0.55 / give + 1)) * give` when `n < min`,
/// - `max + (1 - 1 / (d * 0.55 / give + 1)) * give` when `n > max`.
///
/// Throws a [RangeError] if [n], [min], [max], or [give] is not finite, if `min > max`, or if
/// `give <= 0`.
double rubberBand(
  double n, {
  required double min,
  required double max,
  required double give,
}) {
  _checkBand('rubberBand', n, min: min, max: max, give: give);
  if (n < min) return min - _stretch(min - n, give);
  if (n > max) return max + _stretch(n - max, give);
  return n;
}

/// The pull that [rubberBand] shows at [shown]: [rubberBand] the other way round, for the same
/// [min], [max] and [give].
///
/// To catch something with a finger while it is stretched past its end, start the raw drag here, so
/// it goes on from where it is drawn:
///
/// ```dart
/// pulled = unband(offset, min: 0, max: last, give: 80); // the finger goes down
/// pulled += dx; // it moves
/// offset = rubberBand(pulled, min: 0, max: last, give: 80);
/// ```
///
/// Inside `[min, max]`, returns [shown] unchanged. No pull reaches a stretch of the whole [give], so
/// one of more than 95% of it, as a spring that overshoots can show, counts as 95%.
///
/// Throws a [RangeError] as [rubberBand] does.
double unband(
  double shown, {
  required double min,
  required double max,
  required double give,
}) {
  _checkBand('unband', shown, name: 'shown', min: min, max: max, give: give);
  if (shown < min) return min - _unstretch(min - shown, give);
  if (shown > max) return max + _unstretch(shown - max, give);
  return shown;
}

/// How much of a pull past an edge shows at first, before it gets harder.
const _bandEase = 0.55;

double _stretch(double pull, double give) =>
    (1 - 1 / (pull * _bandEase / give + 1)) * give;

double _unstretch(double stretch, double give) =>
    (1 / (1 - math.min(stretch / give, 0.95)) - 1) * give / _bandEase;

void _checkBand(
  String what,
  double n, {
  String name = 'n',
  required double min,
  required double max,
  required double give,
}) {
  if (!n.isFinite) {
    throw RangeError.value(n, name, 'Must be a finite number.');
  }
  if (!min.isFinite) {
    throw RangeError.value(min, 'min', 'Must be a finite number.');
  }
  if (!max.isFinite) {
    throw RangeError.value(max, 'max', 'Must be a finite number.');
  }
  if (min > max) {
    throw RangeError(
      '$what: min ($min) must be less than or equal to max ($max).',
    );
  }
  if (!(give.isFinite && give > 0)) {
    throw RangeError.value(give, 'give', 'Must be a finite number above 0.');
  }
}

/// Returns the target congruent to [to] modulo [period] that is closest to [from].
///
/// Ties at exactly `period / 2` break in the positive direction (`from + period / 2`).
///
/// Throws a [RangeError] if [from] or [to] is not finite, or if [period] is not finite and
/// strictly greater than `0`.
double shortestTarget(double from, double to, double period) {
  if (!from.isFinite) {
    throw RangeError.value(from, 'from', 'Must be a finite number.');
  }
  if (!to.isFinite) {
    throw RangeError.value(to, 'to', 'Must be a finite number.');
  }
  if (!(period.isFinite && period > 0)) {
    throw RangeError.value(
      period,
      'period',
      'Must be a finite number above 0.',
    );
  }
  final delta = ((to - from) % period + period) % period;
  final signed = delta > period / 2 ? delta - period : delta;
  return from + signed;
}

const _mask = 0xffffffff;

/// The low 32 bits of `a * b`, for unsigned 32-bit [a] and [b], exact on every platform.
int _mul32(int a, int b) =>
    ((a & 0xffff) * b + ((((a >> 16) * b) & 0xffff) << 16)) & _mask;

/// Repeatable random numbers from 0 up to 1 for a seed, so a scattered scene is the same each run; use
/// it, never `Random()`.
double Function() seeded(double seed) {
  var state = seed.floor() & _mask;
  return () {
    state = (state + 0x6d2b79f5) & _mask;
    var mixed = _mul32(state ^ (state >> 15), 1 | state);
    mixed =
        ((mixed + _mul32(mixed ^ (mixed >> 7), 61 | mixed)) & _mask) ^ mixed;
    return ((mixed ^ (mixed >> 14)) & _mask) / 4294967296;
  };
}
