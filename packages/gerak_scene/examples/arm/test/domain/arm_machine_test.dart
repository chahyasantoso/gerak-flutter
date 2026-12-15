import 'package:arm/src/domain/arm_effect.dart';
import 'package:arm/src/domain/arm_event.dart';
import 'package:arm/src/domain/arm_machine.dart';
import 'package:arm/src/domain/arm_state.dart';
import 'package:arm/src/domain/spot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('loading ends holding the ball in front', () {
    final step = transition(const Loading(), const Loaded());
    expect((step.state as Holding).spot, Spot.front);
    expect((step.effect as Appear).spot, Spot.front);
  });

  test('nothing happens before the model loads, or on a second load', () {
    const loading = Loading();
    for (final event in [const ReachFor(Spot.far), const Wander()]) {
      final step = transition(loading, event);
      expect(step.state, same(loading));
      expect(step.effect, isA<Unchanged>());
    }
    const holding = Holding(Spot.far);
    expect(transition(holding, const Loaded()).state, same(holding));
  });

  test(
    'reaching for another spot moves the ball; the same spot does nothing',
    () {
      const holding = Holding(Spot.front);
      expect(
        transition(holding, const ReachFor(Spot.front)).state,
        same(holding),
      );
      final step = transition(holding, const ReachFor(Spot.overhead));
      expect((step.state as Holding).spot, Spot.overhead);
      expect((step.effect as MoveTo).spot, Spot.overhead);
    },
  );

  test('the ball wanders, and a spot ends the wander', () {
    final wander = transition(const Holding(Spot.front), const Wander());
    expect(wander.state, isA<Wandering>());
    expect(wander.effect, isA<StartWander>());
    expect(transition(wander.state, const Wander()).effect, isA<Unchanged>());
    final back = transition(wander.state, const ReachFor(Spot.front));
    expect((back.state as Holding).spot, Spot.front);
    expect(back.effect, isA<MoveTo>());
  });

  test('every spot is within the arm\'s reach of 3.6', () {
    for (final spot in Spot.values) {
      final reach = spot.x * spot.x + spot.y * spot.y;
      expect(reach, lessThan(3.6 * 3.6), reason: spot.name);
    }
  });

  group('a tapped point', () {
    test('holds the ball there and moves it', () {
      final step = transition(const Holding(Spot.front), const ReachTo(1.5, 2));
      final state = step.state as HoldingPoint;
      expect((state.x, state.y), (1.5, 2.0));
      final effect = step.effect as MoveToPoint;
      expect((effect.x, effect.y), (1.5, 2.0));
    });

    test('is brought into reach along the line from the shoulder', () {
      final far =
          transition(const Wandering(), const ReachTo(8, 6)).state
              as HoldingPoint;
      expect(far.x, closeTo(reachMax * 0.8, 1e-9));
      expect(far.y, closeTo(reachMax * 0.6, 1e-9));
      final near =
          transition(const Wandering(), const ReachTo(0, 0.1)).state
              as HoldingPoint;
      expect(near.x, closeTo(0, 1e-9));
      expect(near.y, closeTo(reachMin, 1e-9));
      final shoulder =
          transition(const Wandering(), const ReachTo(0, 0)).state
              as HoldingPoint;
      expect((shoulder.x, shoulder.y), (reachMin, 0.0));
    });

    test('waits while loading, and a spot still works after it', () {
      expect(
        transition(const Loading(), const ReachTo(1, 1)).state,
        isA<Loading>(),
      );
      final back = transition(
        const HoldingPoint(1, 1),
        const ReachFor(Spot.far),
      );
      expect((back.state as Holding).spot, Spot.far);
    });
  });

  test('a tapped point below the floor is lifted to it', () {
    final at =
        transition(const Wandering(), const ReachTo(1, -3)).state
            as HoldingPoint;
    expect(at.x, closeTo(1, 1e-9));
    expect(at.y, closeTo(floorY, 1e-9));
  });
}
