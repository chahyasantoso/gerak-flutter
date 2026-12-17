import 'arm_effect.dart';
import 'arm_event.dart';
import 'arm_state.dart';
import 'spot.dart';

/// One step of the demo: the next state and the effect to show. Pure, so tests need no engine.
/// An event that changes nothing returns the same state object and [Unchanged].
({ArmState state, ArmEffect effect}) transition(
  ArmState state,
  ArmEvent event,
) {
  const same = Unchanged();
  return switch ((state, event)) {
    (Loading(), Loaded()) => (
      state: const Holding(Spot.front),
      effect: const Appear(Spot.front),
    ),
    (Loading(), _) || (_, Loaded()) => (state: state, effect: same),
    (Holding(spot: final at), ReachFor(:final spot)) when at == spot => (
      state: state,
      effect: same,
    ),
    (_, ReachFor(:final spot)) => (state: Holding(spot), effect: MoveTo(spot)),
    (_, ReachTo(:final x, :final y)) => _reachTo(withinReach(x, y)),
    (Wandering(), Wander()) => (state: state, effect: same),
    (_, Wander()) => (state: const Wandering(), effect: const StartWander()),
  };
}

({ArmState state, ArmEffect effect}) _reachTo(({double x, double y}) at) =>
    (state: HoldingPoint(at.x, at.y), effect: MoveToPoint(at.x, at.y));
