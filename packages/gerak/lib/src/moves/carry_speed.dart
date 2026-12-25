import 'dart:math' as math;

import '../core/types.dart';
import 'check.dart';

/// Has [move] leave at the speed the element already has, for a move that sets its own: an
/// [easeTo], [keyframes] or [along] started while something else still moves the element.
///
/// The speed it had is added to the move's own and dies away over [ms], or by the time the move
/// lands when that comes first, so it still lands where and when it did. `springTo` and the other
/// springs, `arc`, `throwOut` and `follow` carry the speed by themselves and need no wrapper.
///
/// ```dart
/// card.run(carrySpeed(easeTo), const EaseToParams(to: {'x': 200}, ms: 400));
/// ```
///
/// A curve that sets off fast, such as `Eases.cubicOut`, adds its own first speed on top; one that
/// starts gently, such as the default `Eases.cubicInOut`, goes on at exactly the speed it had.
///
/// It is for a run on the clock or a pausable time. A [move] that doesn't tell when it lands must
/// play for at least [ms]. Under reduced motion the move plays as it is.
Move<P> carrySpeed<P>(Move<P> move, {double ms = 300}) {
  checkMs('carrySpeed', ms);
  return Move<P>(
    (t, start, params, world) {
      final pose = move(t, start, params, world);
      if (start.calm) return pose;
      final lands = move.timing(start, params)?.lands;
      final over = math.min(ms, lands ?? ms);
      if (pose == null) {
        if (lands == null && t < ms) {
          throw RangeError('carrySpeed: the move ended inside its $ms ms.');
        }
        return null;
      }
      if (t >= over) return pose;
      // Leaves at a slope of 1 and is flat, at 0, by the end.
      final u = t / over;
      final seconds = u * (1 - u) * (1 - u) * over / 1000;
      return {
        for (final MapEntry(key: name, :value) in pose.entries)
          name: value + (start.speed[name] ?? 0) * seconds,
      };
    },
    name: move.name,
    timing: move.timing,
    holds: move.holds,
  );
}
