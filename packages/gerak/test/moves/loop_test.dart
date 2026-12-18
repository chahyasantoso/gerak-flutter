import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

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

void main() {
  group('wrap', () {
    test('wraps positive, zero, and negative times into [0, ms)', () {
      expect(wrap(0, 1000), equals(0));
      expect(wrap(250, 1000), equals(250));
      expect(wrap(1000, 1000), equals(0));
      expect(wrap(3250, 1000), equals(250));
      expect(wrap(-250, 1000), equals(750));
      expect(wrap(-1000, 1000), equals(0));
    });
  });

  group('oscillate', () {
    final from = start({'x': 10, 'y': -5});
    const params = OscillateParams(by: {'x': 20, 'y': 12}, ms: 1000);

    test('equals start at t = 0 with phase 0', () {
      expect(at(oscillate, 0, from, params), equals({'x': 10.0, 'y': -5.0}));
    });

    test('gives bit-identical poses at t and t + 3 * ms', () {
      for (final t in [0.0, 137.0, 250.0, 619.0, 999.0]) {
        final a = at(oscillate, t, from, params);
        final b = at(oscillate, t + 3 * params.ms, from, params);
        expect(b['x'], equals(a['x']));
        expect(b['y'], equals(a['y']));
      }
    });

    test('swings by its peak at quarter and three-quarter period, and supports phase', () {
      expect(at(oscillate, 250, from, params)['x'], closeTo(30, 5e-13));
      expect(at(oscillate, 750, from, params)['x'], closeTo(-10, 5e-13));
      expect(
        at(
          oscillate,
          0,
          from,
          const OscillateParams(
            by: {'x': 20, 'y': 12},
            ms: 1000,
            phase: 0.25,
            fromRest: false,
          ),
        )['x'],
        closeTo(30, 5e-13),
      );
    });

    test(
      'with a phase starts from rest and is in phase after a quarter period',
      () {
        const phased = OscillateParams(by: {'x': 20}, ms: 1000, phase: 0.25);
        const jumped = OscillateParams(
          by: {'x': 20},
          ms: 1000,
          phase: 0.25,
          fromRest: false,
        );
        expect(at(oscillate, 0, from, phased)['x'], closeTo(10, 5e-13));
        // Each step from rest is small: no jump.
        var last = 10.0;
        for (var t = 1000 / 60; t <= 250; t += 1000 / 60) {
          final x = at(oscillate, t, from, phased)['x']!;
          expect((x - last).abs(), lessThan(2), reason: 'at $t');
          last = x;
        }
        for (final t in [250.0, 400.0, 999.0, 3250.0]) {
          expect(
            at(oscillate, t, from, phased)['x'],
            closeTo(at(oscillate, t, from, jumped)['x']!, 5e-12),
          );
        }
      },
    );

    test('swings around 0 when start has no value for a property', () {
      expect(
        at(
          oscillate,
          250,
          start({}),
          const OscillateParams(by: {'x': 15}, ms: 1000),
        )['x'],
        closeTo(15, 5e-13),
      );
    });

    test('refuses bad ms or non-finite numbers', () {
      expect(
        () => oscillate(
          0,
          from,
          const OscillateParams(by: {'x': 10}, ms: 0),
          noWorld,
        ),
        throwsRangeError,
      );
      expect(
        () => oscillate(
          0,
          from,
          const OscillateParams(by: {'x': double.nan}, ms: 1000),
          noWorld,
        ),
        throwsRangeError,
      );
      expect(
        () => oscillate(
          0,
          from,
          const OscillateParams(
            by: {'x': 10},
            ms: 1000,
            phase: double.infinity,
          ),
          noWorld,
        ),
        throwsRangeError,
      );
    });
  });

  group('loop', () {
    final from = start({'x': 0});
    final looped = loop(easeTo, ms: 500);
    const params = EaseToParams(to: {'x': 100}, ms: 500);

    test('gives bit-identical poses at t and t + 3 * ms', () {
      for (final t in [0.0, 73.0, 250.0, 499.0]) {
        final a = at(looped, t, from, params);
        final b = at(looped, t + 3 * 500, from, params);
        expect(b['x'], equals(a['x']));
      }
    });

    test('holds where the inner move ended until the next round', () {
      final shortLoop = loop(easeTo, ms: 500);
      const short = EaseToParams(to: {'x': 100}, ms: 400);
      expect(at(shortLoop, 450, from, short)['x'], closeTo(100, 1e-6));
      expect(at(shortLoop, 499, from, short)['x'], closeTo(100, 1e-6));
      expect(at(shortLoop, 500, from, short)['x'], equals(0));
      expect(
        at(shortLoop, 1200, from, short)['x'],
        equals(at(shortLoop, 200, from, short)['x']),
      );
    });

    test('finds where the inner move ended once, then holds it without calling the move', () {
      var calls = 0;
      final counted = Move<EaseToParams>((t, start, params, world) {
        calls += 1;
        return easeTo(t, start, params, world);
      });
      final shortLoop = loop(counted, ms: 2000);
      const short = EaseToParams(to: {'x': 100}, ms: 400);
      final held = at(shortLoop, 450, from, short);
      expect(held['x'], closeTo(100, 1e-6));
      calls = 0;
      for (var t = 450.0; t < 2000; t += 1000 / 60) {
        expect(at(shortLoop, t, from, short), same(held));
      }
      expect(calls, isZero);
      // A new round moves again, and its wait holds the same pose.
      expect(at(shortLoop, 2200, from, short)['x'], lessThan(100));
      expect(at(shortLoop, 2450, from, short), same(held));
      // Another start finds its own end.
      final other = start({'x': 50});
      expect(at(shortLoop, 450, other, short), isNot(same(held)));
    });

    test('refuses ms that is not above 0', () {
      expect(() => loop(easeTo, ms: 0), throwsRangeError);
      expect(() => loop(easeTo, ms: -10), throwsRangeError);
      expect(() => loop(easeTo, ms: double.nan), throwsRangeError);
    });
  });
}
