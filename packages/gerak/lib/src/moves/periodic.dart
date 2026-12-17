import 'dart:math' as math;

import '../../gerak.dart';
import 'check.dart';
import 'math/numbers.dart';

/// Parameters for [oscillate].
final class OscillateParams {
  /// Peak offset added to each named property's start value.
  final Pose by;

  /// Period of one full cycle, in the run's time units; above 0.
  final double ms;

  /// Starting share of the period.
  final double phase;

  /// With a [phase], whether the wave starts at the start value and blends into its phase over
  /// the first quarter period, so starting it moves nothing. False starts it at its phase: a jump
  /// on an element already shown, but in step from the first frame for one that is new.
  final bool fromRest;

  const OscillateParams({
    required this.by,
    required this.ms,
    this.phase = 0,
    this.fromRest = true,
  });
}

/// Swings each property of `by` around its start value on a sine wave of period `ms`; never ends.
/// With a `phase`, it starts from rest and reaches its phase within a quarter period, unless
/// `fromRest` is false.
final oscillate = Move<OscillateParams>((t, start, params, _) {
  checkMs('oscillate', params.ms);
  final phase = params.phase;
  checkFinite('oscillate', params.by);
  checkNumber('oscillate', 'phase', phase);
  final wrapped = wrap(t + phase * params.ms, params.ms);
  var factor = math.sin((2 * math.pi * wrapped) / params.ms);
  if (params.fromRest && phase != 0) {
    final ramp = t <= 0 ? 0.0 : math.min(1.0, t / (params.ms / 4));
    final blend = ramp * ramp * (3 - 2 * ramp);
    factor -=
        math.sin(2 * math.pi * wrap(phase * params.ms, params.ms) / params.ms) *
        (1 - blend);
  }
  return {
    for (final MapEntry(key: name, value: amplitude) in params.by.entries)
      name: (start.pose[name] ?? identity(name)) + amplitude * factor,
  };
}, name: 'oscillate');

/// Repeats [move] every [ms] (in the run's time units) from the run's start; never ends. When
/// [move] ends before [ms], each round holds the pose it ended at until the next begins, so a
/// short move with a wait after it is one loop.
Move<P> loop<P>(Move<P> move, {required double ms}) {
  checkMs('loop', ms);
  return Move<P>((t, start, params, world) {
    final u = wrap(t, ms);
    final pose = move(u, start, params, world);
    if (pose != null) return pose;
    // Ended before ms: find where by halving the round, and hold that pose.
    if (move(0, start, params, world) == null) return start.pose;
    var lo = 0.0;
    var hi = u;
    for (var i = 0; i < 40 && hi - lo > 1e-9; i += 1) {
      final mid = (lo + hi) / 2;
      if (move(mid, start, params, world) == null) {
        hi = mid;
      } else {
        lo = mid;
      }
    }
    return move(lo, start, params, world)!;
  }, name: move.name);
}
