import 'dart:math' as math;

/// [value] in `[min, max]`; NaN propagates.
double clamp(double value, double min, double max) =>
    value.isNaN ? value : math.max(min, math.min(max, value));

/// The number [share] of the way from [from] to [to].
double mix(double from, double to, double share) => from + (to - from) * share;

/// [t] wrapped into `[0, ms)`, so `0` and `k * ms` give the same bits.
double wrap(double t, double ms) => ((t % ms) + ms) % ms;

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
