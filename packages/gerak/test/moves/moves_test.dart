import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

final class _NoWorld implements World {
  const _NoWorld();
  @override
  Pose poseOf(Identified element, double time) =>
      throw StateError('these moves read no other element');
}

const noWorld = _NoWorld();

Start start(Pose pose, [Pose speed = const {}]) =>
    Start(at: 0, pose: pose, speed: speed, mode: LaneMode.replace);

Pose at<P>(Move<P> move, double t, Start from, P params) {
  final pose = move(t, from, params, noWorld);
  if (pose == null) throw StateError('the move returned null at $t');
  return pose;
}

/// Speed in units per second at `t`, from a 0.01 ms step forward.
double speedAt<P>(Move<P> move, double t, Start from, P params, String name) {
  final now = at(move, t, from, params)[name] ?? 0;
  final next = at(move, t + 0.01, from, params)[name] ?? 0;
  return (next - now) * 100000;
}

/// The first whole ms at which the move returns null, and that it stays null after it.
double endOf<P>(Move<P> move, Start from, P params) {
  var t = 0.0;
  while (move(t, from, params, noWorld) != null) {
    t += 1;
  }
  for (final later in [t + 1, t + 10, t + 1000]) {
    expect(move(later, from, params, noWorld), isNull);
  }
  return t;
}

void main() {
  group('springTo', () {
    final from = start({'x': 10, 'opacity': 0.2}, {'x': 300, 'opacity': -1});
    const params = SpringToParams(to: {'x': 100, 'opacity': 1});

    test('starts where the element is and as fast as it moves', () {
      expect(at(springTo, 0, from, params)['x'], closeTo(10, 5e-13));
      expect(at(springTo, 0, from, params)['opacity'], closeTo(0.2, 5e-13));
      expect(speedAt(springTo, 0, from, params, 'x'), closeTo(300, 0.5));
      expect(speedAt(springTo, 0, from, params, 'opacity'), closeTo(-1, 0.05));
    });

    test('lands on its target exactly, holds it 1 ms, and then returns null for good', () {
      final end = endOf(springTo, from, params);
      expect(end, greaterThan(300));
      expect(
        at(springTo, end - 1, from, params),
        equals({'x': 100.0, 'opacity': 1.0}),
      );
      expect(
        ((at(springTo, end - 2, from, params)['x'] ?? 0) - 100).abs(),
        lessThan(0.01),
      );
    });

    test('rings past its target when lightly damped', () {
      const light = SpringToParams(to: {'x': 100}, damping: 6);
      final peak = everyMs(0, 800)
          .map((t) => at(springTo, t, start({'x': 0}), light)['x'] ?? 0)
          .reduce(math.max);
      expect(peak, greaterThan(110));
    });

    test('finishes at once when already there and still', () {
      final still = start({'x': 5});
      expect(
        at(springTo, 0, still, const SpringToParams(to: {'x': 5})),
        equals({'x': 5.0}),
      );
      expect(
        springTo(1, still, const SpringToParams(to: {'x': 5}), noWorld),
        isNull,
      );
    });
  });

  group('kick', () {
    final from = start({'rotate': 4}, {'rotate': 0});
    const params = KickParams(speed: {'rotate': 400});

    test(
      "leaves home in the kick's direction and settles back on it exactly",
      () {
        expect(at(kick, 0, from, params)['rotate'], equals(4));
        expect(at(kick, 30, from, params)['rotate'] ?? 0, greaterThan(5));
        final end = endOf(kick, from, params);
        expect(at(kick, end - 1, from, params), equals({'rotate': 4.0}));
      },
    );

    test('adds to the speed the property already had', () {
      final moving = start({'x': 0}, {'x': -100});
      expect(
        speedAt(kick, 0, moving, const KickParams(speed: {'x': 400}), 'x'),
        closeTo(300, 0.5),
      );
    });

    test('E72: settles on `rest` when given, so a knock on a knock still ringing comes back to it', () {
      final ringing = start({'y': -0.2}, {'y': 3});
      const knock = KickParams(speed: {'y': -0.9}, rest: {'y': 0});
      final end = endOf(kick, ringing, knock);
      expect(at(kick, 0, ringing, knock), equals({'y': -0.2}));
      expect(at(kick, end - 1, ringing, knock), equals({'y': 0.0}));
      const bare = KickParams(speed: {'y': -0.9});
      expect(
        at(kick, endOf(kick, ringing, bare) - 1, ringing, bare),
        equals({'y': -0.2}),
      );
    });

    test('ignores `rest` keys it does not kick', () {
      const withRest = KickParams(speed: {'rotate': 400}, rest: {'x': 5});
      final end = endOf(kick, from, withRest);
      expect(at(kick, end - 1, from, withRest), equals({'rotate': 4.0}));
    });

    test('E88: with no `rest`, settles at the identity in an add lane and where it began in a replace lane', () {
      const knock = KickParams(speed: {'scale': 0.9});
      const added = Start(
        at: 0,
        pose: {'scale': 1.05},
        speed: {'scale': 0.3},
        mode: LaneMode.add,
      );
      const replaced = Start(
        at: 0,
        pose: {'scale': 1.05},
        speed: {'scale': 0.3},
        mode: LaneMode.replace,
      );
      expect(at(kick, 0, added, knock), equals({'scale': 1.05}));
      expect(
        at(kick, endOf(kick, added, knock) - 1, added, knock),
        equals({'scale': 1.0}),
      );
      expect(
        at(kick, endOf(kick, replaced, knock) - 1, replaced, knock),
        equals({'scale': 1.05}),
      );
      const rested = KickParams(speed: {'scale': 0.9}, rest: {'scale': 2});
      expect(
        at(kick, endOf(kick, added, rested) - 1, added, rested),
        equals({'scale': 2.0}),
      );
    });
  });

  group('E87: a key missing from a start built by hand is its identity', () {
    final empty = start({});

    test('kick begins scale and opacity at 1 and x at 0', () {
      const knock = KickParams(speed: {'scale': 1, 'opacity': 1, 'x': 1});
      expect(
        at(kick, 0, empty, knock),
        equals({'scale': 1.0, 'opacity': 1.0, 'x': 0.0}),
      );
    });

    test('springTo begins scale at 1', () {
      expect(
        at(
          springTo,
          0,
          empty,
          const SpringToParams(to: {'scale': 1.2}),
        )['scale'],
        closeTo(1, 5e-13),
      );
    });

    test('oscillate swings scale around 1', () {
      const params = OscillateParams(by: {'scale': 0.1}, ms: 400);
      expect(at(oscillate, 0, empty, params)['scale'], closeTo(1, 5e-13));
      expect(at(oscillate, 100, empty, params)['scale'], closeTo(1.1, 5e-13));
    });
  });

  group('easeTo', () {
    final from = start({'x': 0, 'scale': 1});
    final params = EaseToParams(
      to: {'x': 80, 'scale': 2},
      ms: 400,
      ease: Eases.quadOut,
    );

    test('follows its curve from where the element is', () {
      expect(at(easeTo, 0, from, params), equals({'x': 0.0, 'scale': 1.0}));
      expect(
        at(easeTo, 200, from, params)['x'],
        closeTo(80 * Eases.quadOut(0.5), 5e-10),
      );
    });

    test(
      'ends exactly at `ms`, holds 1 ms, and then returns null for good',
      () {
        expect(
          at(easeTo, 400, from, params),
          equals({'x': 80.0, 'scale': 2.0}),
        );
        expect(
          at(easeTo, 400.9, from, params),
          equals({'x': 80.0, 'scale': 2.0}),
        );
        expect(endOf(easeTo, from, params), equals(401));
      },
    );

    test('refuses a duration that is not above 0', () {
      expect(
        () => easeTo(0, from, const EaseToParams(to: {'x': 1}, ms: 0), noWorld),
        throwsRangeError,
      );
    });

    test('starts a property absent from start.pose from its identity, not its target', () {
      final empty = start({});
      final mid = at(
        easeTo,
        200,
        empty,
        const EaseToParams(
          to: {'opacity': 0, 'scale': 2, 'x': 100},
          ms: 400,
          ease: Eases.linear,
        ),
      );
      expect(mid['opacity'], closeTo(0.5, 5e-10));
      expect(mid['scale'], closeTo(1.5, 5e-10));
      expect(mid['x'], closeTo(50, 5e-10));
    });
  });

  group('arc', () {
    final from = start({'x': 0, 'y': 0}, {'x': 200, 'y': 0});
    const params = ArcParams(to: {'x': 120, 'y': 40}, ms: 500, height: 60);

    test('leaves at the speed the element already had in x', () {
      expect(at(arc, 0, from, params), equals({'x': 0.0, 'y': 0.0}));
      expect(speedAt(arc, 0, from, params, 'x'), closeTo(200, 0.5));
    });

    test('lifts above the straight line by about its height at the middle', () {
      final middle = at(arc, 250, from, params);
      expect(middle['y'] ?? 0, closeTo(20 - 60, 0.5));
    });

    test('arrives exactly, at rest, and then returns null', () {
      expect(at(arc, 500, from, params), equals({'x': 120.0, 'y': 40.0}));
      expect(speedAt(arc, 499.98, from, params, 'x').abs(), lessThan(1));
      expect(endOf(arc, from, params), equals(501));
    });

    test('adds no speed in y at either end, whatever its height', () {
      final falling = start({'x': 0, 'y': 0}, {'x': 0, 'y': 90});
      const high = ArcParams(to: {'x': 100, 'y': 0}, ms: 500, height: 200);
      expect(speedAt(arc, 0, falling, high, 'y'), closeTo(90, 0.5));
      expect(speedAt(arc, 499.98, falling, high, 'y').abs(), lessThan(1));
    });
  });

  group('bad params', () {
    final from = start({'x': 0, 'y': 0});

    test('refuse a spring that never settles', () {
      expect(
        () => springTo(
          0,
          from,
          const SpringToParams(to: {'x': 1}, damping: 0),
          noWorld,
        ),
        throwsRangeError,
      );
      expect(
        () => kick(
          0,
          from,
          const KickParams(speed: {'x': 1}, damping: 0),
          noWorld,
        ),
        throwsRangeError,
      );
      expect(
        () => springTo(
          0,
          start({'x': 1}),
          const SpringToParams(to: {'x': 1}, stiffness: -1),
          noWorld,
        ),
        throwsRangeError,
      );
    });

    test('refuse numbers that are not finite, instead of drawing NaN', () {
      expect(
        () => springTo(
          0,
          from,
          const SpringToParams(to: {'x': double.nan}),
          noWorld,
        ),
        throwsRangeError,
      );
      expect(
        () => kick(
          0,
          from,
          const KickParams(speed: {'x': double.infinity}),
          noWorld,
        ),
        throwsRangeError,
      );
      expect(
        () => kick(
          0,
          from,
          const KickParams(speed: {'x': 1}, rest: {'x': double.nan}),
          noWorld,
        ),
        throwsRangeError,
      );
      expect(
        () => easeTo(
          0,
          from,
          const EaseToParams(to: {'x': double.nan}, ms: 100),
          noWorld,
        ),
        throwsRangeError,
      );
      expect(
        () => arc(
          0,
          from,
          const ArcParams(to: {'x': 1}, ms: 100, height: double.nan),
          noWorld,
        ),
        throwsRangeError,
      );
      expect(
        () => throwOut(
          0,
          from,
          const ThrowOutParams(vx: double.nan, vy: 0, ms: 100),
          noWorld,
        ),
        throwsRangeError,
      );
    });
  });

  group('throwOut', () {
    final from = start(
      {'x': 10, 'y': 0, 'opacity': 1, 'rotate': 0},
      {'x': 50, 'y': 0},
    );
    const params = ThrowOutParams(
      vx: 100,
      vy: -400,
      gravity: 1000,
      spin: 90,
      ms: 600,
    );

    test(
      "flies with its own speed plus the throw's, and falls under gravity",
      () {
        expect(
          at(throwOut, 0, from, params),
          equals({'x': 10.0, 'y': 0.0, 'rotate': 0.0, 'opacity': 1.0}),
        );
        expect(speedAt(throwOut, 0, from, params, 'x'), closeTo(150, 0.5));
        double y(double t) => at(throwOut, t, from, params)['y'] ?? 0;
        expect((y(200) - 2 * y(100) + y(0)) / 0.01, closeTo(1000, 5e-7));
      },
    );

    test('turns by its spin and fades out by its end', () {
      expect(at(throwOut, 300, from, params)['rotate'], closeTo(27, 5e-10));
      expect(at(throwOut, 600, from, params)['opacity'], equals(0));
      expect(endOf(throwOut, from, params), equals(601));
    });

    test('leaves rotate and opacity alone when it has no spin and no fade', () {
      expect(
        at(
          throwOut,
          10,
          from,
          const ThrowOutParams(vx: 0, vy: 0, ms: 100, fade: false),
        ).keys.toList(),
        equals(['x', 'y']),
      );
    });
  });

  group('the moves on the engine', () {
    test('three springTo runs 80 ms apart keep pose and speed continuous', () {
      final b = bench();
      final node = Node('spring');
      const Pose rest = {'x': 0};
      final el = b.engine.element(node, rest);
      final damping = 2 * math.sqrt(60);
      el.run(
        springTo,
        SpringToParams(to: {'x': 60}, stiffness: 60, damping: damping),
      );
      final ms = everyMs(0, 2000);
      drive(b.clock, ms, <double, void Function()>{
        80: () => el.run(
          springTo,
          SpringToParams(to: {'x': -40}, stiffness: 60, damping: damping),
        ),
        160: () => el.run(
          springTo,
          SpringToParams(to: {'x': 80}, stiffness: 60, damping: damping),
        ),
      });
      final xs = track(b.writer, node, 'x', ms, rest);

      expect(xs.reduce(math.max), greaterThan(70));
      expect(largestStep(xs), lessThan(0.5));
      expect(largestSpeedStep(xs), lessThan(0.02));
    });

    test('an arc re-targeted mid-flight keeps pose and speed continuous', () {
      final b = bench();
      final node = Node('cookie');
      const Pose rest = {'x': 0, 'y': 0};
      final el = b.engine.element(node, rest);
      final flight = el.run(
        arc,
        const ArcParams(to: {'x': 120, 'y': 40}, ms: 600, height: 50),
      );
      final ms = everyMs(0, 1200);
      drive(b.clock, ms, <double, void Function()>{
        250: () => flight.change(
          const ArcParams(to: {'x': 60, 'y': 40}, ms: 500, height: 20),
        ),
      });
      for (final name in ['x', 'y']) {
        final values = track(b.writer, node, name, ms, rest);
        expect(largestStep(values), lessThan(0.5), reason: name);
        expect(largestSpeedStep(values), lessThan(0.02), reason: name);
      }
      expect(read(b.writer, node, 'x', 1200, rest), equals(60));
    });

    test('each move that ends rests exactly on its end pose, whatever the frame rate', () {
      final cases = <(String, void Function(Element<Node>), Pose)>[
        (
          'springTo',
          (el) => el.run(springTo, const SpringToParams(to: {'x': 33.3})),
          {'x': 33.3},
        ),
        (
          'kick',
          (el) => el.run(kick, const KickParams(speed: {'x': 500})),
          {'x': 0},
        ),
        (
          'easeTo',
          (el) =>
              el.run(easeTo, const EaseToParams(to: {'x': 33.3}, ms: 333.3)),
          {'x': 33.3},
        ),
        (
          'arc',
          (el) => el.run(
            arc,
            const ArcParams(to: {'x': 33.3, 'y': 7}, ms: 333.3, height: 20),
          ),
          {'x': 33.3, 'y': 7},
        ),
      ];
      for (final (name, begin, end) in cases) {
        for (final hz in [60.0, 144.0]) {
          final b = bench();
          final node = Node(name);
          const Pose rest = {'x': 0, 'y': 0};
          begin(b.engine.element(node, rest));
          drive(b.clock, frames(hz, 3000));
          for (final MapEntry(:key, :value) in end.entries) {
            expect(
              read(b.writer, node, key, 3000, rest),
              equals(value),
              reason: '$name at $hz Hz',
            );
          }
          expect(b.clock.pending(), isFalse, reason: '$name at $hz Hz');
        }
      }
    });
  });
}
