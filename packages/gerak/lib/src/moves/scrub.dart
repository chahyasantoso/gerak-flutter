import '../../gerak.dart';
import 'check.dart';
import 'math/numbers.dart';

/// Clamps `t` to `[0, ms]` so a value-driven run never ends and plays backwards when the value
/// falls; throws if [move] returns null inside `[0, ms]`.
Move<P> scrub<P>(Move<P> move, {required double ms}) {
  checkMs('scrub', ms);
  return Move<P>((t, start, params, world) {
    final pose = move(clamp(t, 0, ms), start, params, world);
    if (pose == null) throw RangeError('scrub: move ended inside [0, ms].');
    return pose;
  }, name: move.name);
}

/// A pose as a function of a value's number: run on a value (such as `routeValue`, `scrollValue`,
/// or `engine.smooth`), its `t` is the value's current number. Run without a value, `t` is the ms
/// since it began, for motion that is a function of time; it never ends.
final onValue = Move<Pose Function(double t)>(
  (t, _, at, _) => at(t),
  name: 'onValue',
);

/// A move whose pose is its own time under the key it is given: run on a value, the key follows
/// the number.
final valueAsPose = Move<String>(
  (t, _, key, _) => {key: t},
  name: 'valueAsPose',
);
