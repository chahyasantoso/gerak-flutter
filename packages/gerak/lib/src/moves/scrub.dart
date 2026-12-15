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
