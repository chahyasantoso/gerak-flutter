import '../core/types.dart';
import 'decay.dart' as decay_moves;
import 'math/decay.dart';
import 'math/ease.dart';
import 'math/spring.dart';
import 'springs.dart' as springs;
import 'timed.dart' as timed;

Map<String, double>? _toDoubleMap(Map<String, num>? values) {
  if (values == null) return null;
  return {
    for (final MapEntry(:key, :value) in values.entries) key: value.toDouble(),
  };
}

/// Shorthand methods on [Element] that delegate directly to [Element.run] for common moves.
extension ElementMotionShortcuts<N> on Element<N> {
  /// Springs each property of [to] there, delegating to `run(springTo, SpringToParams(...))`.
  Run<springs.SpringToParams> springTo(
    Pose to, {
    SpringOptions? spring,
    num? stiffness,
    num? damping,
    Map<String, num>? wrap,
    String? lane,
    double? at,
    Signal? time,
  }) => run(
    springs.springTo,
    springs.SpringToParams(
      to: to,
      spring: spring,
      stiffness: stiffness?.toDouble(),
      damping: damping?.toDouble(),
      wrap: _toDoubleMap(wrap),
    ),
    lane: lane,
    at: at,
    time: time,
  );

  /// Places each property of [to] there at once, at [at] or now, delegating to `run(jumpTo, to)`.
  Run<Pose> jumpTo(Pose to, {String? lane, double? at}) =>
      run(timed.jumpTo, to, lane: lane, at: at);

  /// Eases each property of [to] there over [ms] milliseconds, delegating to
  /// `run(easeTo, EaseToParams(...))`.
  Run<timed.EaseToParams> easeTo(
    Pose to, {
    required num ms,
    Ease? ease,
    Map<String, num>? wrap,
    Map<String, num>? distance,
    String? lane,
    double? at,
    Signal? time,
  }) => run(
    timed.easeTo,
    timed.EaseToParams(
      to: to,
      ms: ms.toDouble(),
      ease: ease,
      wrap: _toDoubleMap(wrap),
      distance: _toDoubleMap(distance),
    ),
    lane: lane,
    at: at,
    time: time,
  );

  /// Adds [speed] to each named property's speed and springs it to [rest], delegating to
  /// `run(kick, KickParams(...))`.
  Run<springs.KickParams> kick(
    Pose speed, {
    Pose? rest,
    SpringOptions? spring,
    num? stiffness,
    num? damping,
    String? lane,
    double? at,
    Signal? time,
  }) => run(
    springs.kick,
    springs.KickParams(
      speed: speed,
      rest: rest,
      spring: spring,
      stiffness: stiffness?.toDouble(),
      damping: damping?.toDouble(),
    ),
    lane: lane,
    at: at,
    time: time,
  );

  /// Offsets `x` and `y` at the start and springs each back to 0, delegating to
  /// `run(shift, ShiftParams(...))`.
  Run<springs.ShiftParams> shift({
    num? x,
    num? y,
    SpringOptions? spring,
    num? stiffness,
    num? damping,
    String? lane,
    double? at,
    Signal? time,
  }) => run(
    springs.shift,
    springs.ShiftParams(
      x: x?.toDouble(),
      y: y?.toDouble(),
      spring: spring,
      stiffness: stiffness?.toDouble(),
      damping: damping?.toDouble(),
    ),
    lane: lane,
    at: at,
    time: time,
  );

  /// Projects a fling landing for [key], resolves a snap target from [points], [snap], or [target],
  /// and springs there while preserving momentum, delegating to `run(snapTo, SnapToParams(...))`.
  Run<decay_moves.SnapToParams> snapTo({
    required String key,
    List<num>? points,
    double Function(double projected)? snap,
    decay_moves.SnapTarget? target,
    num rate = decayRateNormal,
    num? speed,
    SpringOptions? spring,
    num? stiffness,
    num? damping,
    num? wrap,
    String? lane,
    double? at,
    Signal? time,
  }) => run(
    decay_moves.snapTo,
    decay_moves.SnapToParams(
      key: key,
      points: points?.map((p) => p.toDouble()).toList(growable: false),
      snap: snap,
      target: target,
      rate: rate.toDouble(),
      speed: speed?.toDouble(),
      spring: spring,
      stiffness: stiffness?.toDouble(),
      damping: damping?.toDouble(),
      wrap: wrap?.toDouble(),
    ),
    lane: lane,
    at: at,
    time: time,
  );

  /// Coasts each property in [keys] to a stop under exponential drag, delegating to
  /// `run(decay, DecayParams(...))`.
  Run<decay_moves.DecayParams> decay({
    required List<String> keys,
    num rate = decayRateNormal,
    num restSpeed = decayRestSpeed,
    Pose? speed,
    String? lane,
    double? at,
    Signal? time,
  }) => run(
    decay_moves.decay,
    decay_moves.DecayParams(
      keys: keys,
      rate: rate.toDouble(),
      restSpeed: restSpeed.toDouble(),
      speed: speed,
    ),
    lane: lane,
    at: at,
    time: time,
  );
}
