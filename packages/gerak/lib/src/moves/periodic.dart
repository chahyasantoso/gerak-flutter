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

  const OscillateParams({required this.by, required this.ms, this.phase = 0});
}

/// Swings each property of `by` around its start value on a sine wave of period `ms`; never ends.
final oscillate = Move<OscillateParams>((t, start, params, _) {
  checkMs('oscillate', params.ms);
  final phase = params.phase;
  checkFinite('oscillate', {...params.by, 'phase': phase});
  final wrapped = wrap(t + phase * params.ms, params.ms);
  final factor = math.sin((2 * math.pi * wrapped) / params.ms);
  return {
    for (final MapEntry(key: name, value: amplitude) in params.by.entries)
      name: (start.pose[name] ?? identity(name)) + amplitude * factor,
  };
}, name: 'oscillate');

/// Repeats [move] every [ms] (in the run's time units) from the run's start; never ends, and
/// throws if [move] ends before [ms].
Move<P> loop<P>(Move<P> move, {required double ms}) {
  checkMs('loop', ms);
  return Move<P>((t, start, params, world) {
    final pose = move(wrap(t, ms), start, params, world);
    if (pose == null) throw RangeError('loop: move ended before ms.');
    return pose;
  }, name: move.name);
}
