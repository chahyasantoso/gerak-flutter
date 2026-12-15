import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart' as fx;

final class Particle {
  final int i;
  Particle(this.i);

  @override
  String toString() => 'Particle($i)';
}

/// The poses `node` was written at 16, 26 and 42 ms when `first` and then `second` are called at
/// 10 ms, each after a burst of particles, on a page `setup` made at 0 ms.
List<Pose?> framesOf<T>(
  T Function(Engine<Particle> engine) setup,
  Particle Function(T made) node,
  void Function(T made) first,
  void Function(T made) second,
) {
  final clock = ManualClock(0);
  final writer = CollectingWriter<Particle>(clock);
  final engine = createEngine(clock: clock, writer: writer);
  final made = setup(engine);
  clock.step(10);
  void burstAt(int from) {
    for (var i = from; i < from + 20; i += 1) {
      engine
          .element(Particle(i), {'x': 0})
          .run(easeTo, const EaseToParams(to: {'x': 10}, ms: 100));
    }
  }

  burstAt(100);
  first(made);
  burstAt(200);
  second(made);
  clock.step(16);
  clock.step(16);
  return [
    for (final time in [16.0, 26.0, 42.0]) writer.poseAt(node(made), time),
  ];
}

const batch = 200;

final class _QuietWriter extends Writer<Particle> {
  @override
  void write(Particle node, Pose pose) {}

  @override
  void detach(Particle node, {bool keep = false}) {}
}

final class Quiet {
  final Engine<Particle> engine;
  final ManualClock clock;
  Quiet(this.engine, this.clock);
  void step(double ms) => clock.step(ms);
}

Quiet quiet() {
  final clock = ManualClock(0);
  return Quiet(createEngine(clock: clock, writer: _QuietWriter()), clock);
}

double _ms(Stopwatch watch) => watch.elapsedMicroseconds / 1000;

/// The ms the fastest of five rounds took to make `batch` elements with a run each and to remove
/// them, beside `settled` elements whose moves have ended.
({double make, double remove}) beside(int settled) {
  final q = quiet();
  for (var i = 0; i < settled; i += 1) {
    q.engine
        .element(Particle(i), {'x': 0})
        .run(easeTo, const EaseToParams(to: {'x': 10}, ms: 16));
  }
  q.step(16);
  q.step(16);
  var make = double.infinity;
  var remove = double.infinity;
  for (var round = 0; round < 5; round += 1) {
    final made = <Element<Particle>>[];
    var watch = Stopwatch()..start();
    for (var i = 0; i < batch; i += 1) {
      final element = q.engine.element(Particle(i), {'x': 0});
      element.run(easeTo, const EaseToParams(to: {'x': 10}, ms: 16));
      made.add(element);
    }
    make = math.min(make, _ms(watch));
    q.step(16);
    watch = Stopwatch()..start();
    for (final element in made) {
      element.remove();
    }
    remove = math.min(remove, _ms(watch));
    q.step(16);
  }
  return (make: make, remove: remove);
}

/// The ms the fastest of three rounds took to make `count` elements with a run each at one time,
/// each run starting at once or `later` ms apart.
double burst(int count, double later) {
  var best = double.infinity;
  for (var round = 0; round < 3; round += 1) {
    final q = quiet();
    final watch = Stopwatch()..start();
    for (var i = 0; i < count; i += 1) {
      q.engine
          .element(Particle(i), {'x': 0})
          .run(
            easeTo,
            const EaseToParams(to: {'x': 10}, ms: 16),
            at: i * later,
          );
    }
    best = math.min(best, _ms(watch));
  }
  return best;
}

typedef _Made = ({Particle node, Value value, Element<Particle> element});

void main() {
  group('E40: a call costs what it can change', () {
    test('makes and removes elements beside 4000 settled ones nearly as fast as beside 200', () {
      beside(200);
      final few = beside(200);
      final many = beside(4000);
      expect(many.make, lessThan(few.make * 4));
      expect(many.remove, lessThan(few.remove * 4));
    });

    test('makes 4000 elements at one time, or scheduled later, in well under the 64 times a cost per pair would take', () {
      burst(500, 0);
      expect(burst(4000, 0), lessThan(burst(500, 0) * 32));
      expect(burst(4000, 1), lessThan(burst(500, 1) * 32));
    });

    test("a follower's takeover and its leader's change at one time, among a burst, draw the same in either order", () {
      List<Pose?> frames(bool leaderFirst) {
        final clock = ManualClock(0);
        final writer = CollectingWriter<Particle>(clock);
        final engine = createEngine(clock: clock, writer: writer);
        final leaderNode = Particle(0);
        final followerNode = Particle(1);
        final leader = engine.element(leaderNode, {'x': 0});
        final follower = engine.element(followerNode, {'x': 0});
        leader.lane('lift', mode: LaneMode.add, weight: 0);
        leader.run(
          easeTo,
          const EaseToParams(to: {'x': 100}, ms: 1),
          lane: 'lift',
        );
        follower.run(
          follow,
          FollowParams(target: leader, ms: 0, props: const ['x']),
        );
        clock.step(10);
        void burstAt(int from) {
          for (var i = from; i < from + 20; i += 1) {
            engine
                .element(Particle(i), {'x': 0})
                .run(easeTo, const EaseToParams(to: {'x': 10}, ms: 100));
          }
        }

        // A lane's weight counts at every time, so this moves the leader at the call's own time too.
        void moveLeader() {
          leader.lane('lift', mode: LaneMode.add, weight: 1);
        }

        void takeOver() {
          follower.run(easeTo, const EaseToParams(to: {'x': 0}, ms: 50));
        }

        burstAt(2);
        if (leaderFirst) {
          moveLeader();
        } else {
          takeOver();
        }
        burstAt(22);
        if (leaderFirst) {
          takeOver();
        } else {
          moveLeader();
        }
        clock.step(16);
        clock.step(16);
        return [
          for (final time in [16.0, 26.0, 42.0])
            writer.poseAt(followerNode, time),
        ];
      }

      expect(frames(false), equals(frames(true)));
    });

    test('a takeover of a run on a value and a set of that value at one time draw the same in either order', () {
      _Made setup(Engine<Particle> engine) {
        final node = Particle(0);
        final value = engine.value(0);
        final element = engine.element(node, {'x': 0});
        element.run(fx.follow, 1000.0, time: value);
        return (node: node, value: value, element: element);
      }

      void set(_Made made) => made.value.set(40);
      void takeOver(_Made made) {
        made.element.run(easeTo, const EaseToParams(to: {'x': 0}, ms: 50));
      }

      expect(
        framesOf(setup, (made) => made.node, takeOver, set),
        equals(framesOf(setup, (made) => made.node, set, takeOver)),
      );
    });

    test("a follower's takeover and a set of its leader's value at one time draw the same in either order", () {
      _Made setup(Engine<Particle> engine) {
        final node = Particle(1);
        final value = engine.value(0);
        final leader = engine.element(Particle(0), {'x': 0});
        leader.run(fx.follow, 1000.0, time: value);
        final follower = engine.element(node, {'x': 0});
        follower.run(
          follow,
          FollowParams(target: leader, ms: 0, props: const ['x']),
        );
        return (node: node, value: value, element: follower);
      }

      void set(_Made made) => made.value.set(40);
      void takeOver(_Made made) {
        made.element.run(easeTo, const EaseToParams(to: {'x': 0}, ms: 50));
      }

      expect(
        framesOf(setup, (made) => made.node, takeOver, set),
        equals(framesOf(setup, (made) => made.node, set, takeOver)),
      );
    });

    test('a takeover above a lane weighted by a value and a set of that value at one time draw the same in either order', () {
      _Made setup(Engine<Particle> engine) {
        final node = Particle(0);
        final value = engine.value(0);
        final element = engine.element(node, {'x': 0});
        element.lane('lift', mode: LaneMode.add, weightBy: value);
        element.run(
          easeTo,
          const EaseToParams(to: {'x': 100}, ms: 1),
          lane: 'lift',
        );
        element.lane('top', mode: LaneMode.replace, order: 9);
        return (node: node, value: value, element: element);
      }

      void set(_Made made) => made.value.set(1);
      void takeOver(_Made made) {
        made.element.run(
          easeTo,
          const EaseToParams(to: {'x': 0}, ms: 50),
          lane: 'top',
        );
      }

      expect(
        framesOf(setup, (made) => made.node, takeOver, set),
        equals(framesOf(setup, (made) => made.node, set, takeOver)),
      );
    });

    test(
      'a set whose learning drops a throwing run relearns every element',
      () {
        final clock = ManualClock(0);
        final writer = CollectingWriter<Particle>(clock);
        final engine = createEngine(clock: clock, writer: writer);
        final unrelated = engine.value(0);
        final node = Particle(0);
        final element = engine.element(node, {'x': 0});
        element.lane('mid', mode: LaneMode.replace, order: 1);
        element.lane('top', mode: LaneMode.replace, order: 2);
        element.run(
          Move<Object?>((t, _, _, _) {
            if (t >= 6 && t <= 8) throw StateError('boom');
            return {'x': 50};
          }),
          null,
          at: 0,
        );
        element.run(
          easeTo,
          const EaseToParams(to: {'x': 100}, ms: 100),
          lane: 'mid',
          at: 10,
        );
        element.run(
          Move<Object?>((t, _, _, _) => t > 1 ? null : {'y': 1}),
          null,
          lane: 'top',
          at: 7,
        );
        clock.set(10);
        expect(
          () => unrelated.set(1),
          throwsA(predicate((Object? e) => e.toString().contains('boom'))),
        );
        clock.to(10);
        expect(writer.poseAt(node, 10), equals({'x': 0, 'y': 1}));
      },
    );
  });
}
