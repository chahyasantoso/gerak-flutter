import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

/// A target moving right at 100 px per second from x 200, at y 50.
final class _World implements World {
  const _World();
  @override
  Pose poseOf(Identified element, double time) => {
    'x': 200 + time / 10,
    'y': 50,
  };
}

final class _Target implements Identified {
  const _Target();
  @override
  int get id => 0;
}

const world = _World();
const target = _Target();
const start = Start(
  at: 1000,
  pose: {'x': 0, 'y': 0},
  speed: {'x': 300, 'y': -100},
  mode: LaneMode.replace,
);

Pose pose(double t, FollowParams params) {
  final result = follow(t, start, params, world);
  if (result == null) throw StateError('follow ended');
  return result;
}

void main() {
  group('follow', () {
    test('starts where the element is, as fast as it moves', () {
      const params = FollowParams(target: target, ms: 300);
      expect(pose(0, params), equals({'x': 0.0, 'y': 0.0}));
      expect((pose(0.01, params)['x'] ?? 0) * 100000, closeTo(300, 5));
      expect((pose(0.01, params)['y'] ?? 0) * 100000, closeTo(-100, 5));
    });

    test(
      'sits on the target plus offset once the catch is over, and never ends',
      () {
        const params = FollowParams(
          target: target,
          ms: 300,
          offset: {'x': 10, 'y': -24},
        );
        expect(
          pose(300, params),
          equals({'x': 200 + 1300 / 10 + 10, 'y': 26.0}),
        );
        expect(
          pose(5000, params),
          equals({'x': 200 + 6000 / 10 + 10, 'y': 26.0}),
        );
      },
    );

    test('follows only the properties it names', () {
      expect(
        pose(
          400,
          const FollowParams(target: target, props: ['y']),
        ).keys.toList(),
        equals(['y']),
      );
    });

    test('joins immediately when ms is 0 and matches target velocity at the end of the catch', () {
      expect(
        pose(
          0,
          const FollowParams(
            target: target,
            ms: 0,
            offset: {'x': 10, 'y': -24},
          ),
        ),
        equals({'x': 310.0, 'y': 26.0}),
      );
      const params = FollowParams(
        target: target,
        ms: 300,
        offset: {'x': 10, 'y': -24},
      );
      final before = pose(300 - 0.01, params);
      final end = pose(300, params);
      expect(
        ((end['x'] ?? 0) - (before['x'] ?? 0)) * 100000,
        closeTo(100, 0.5),
      );
      expect(((end['y'] ?? 0) - (before['y'] ?? 0)) * 100000, closeTo(0, 0.5));
    });

    test('refuses a catch time below 0 or numbers that are not finite', () {
      expect(
        () =>
            follow(0, start, const FollowParams(target: target, ms: -1), world),
        throwsRangeError,
      );
      expect(
        () => follow(
          0,
          start,
          const FollowParams(target: target, offset: {'x': double.nan}),
          world,
        ),
        throwsRangeError,
      );
    });

    test('catches a moving leader on the engine with no pose or speed step, then stays on it', () {
      final b = bench();
      final paddleNode = Node('paddle');
      final ballNode = Node('ball');
      final paddle = b.engine.element(paddleNode, {'x': 0, 'y': 0});
      final ball = b.engine.element(ballNode, {'x': -40, 'y': -40});
      final damping = 2 * math.sqrt(60);
      paddle.run(
        springTo,
        SpringToParams(to: {'x': 60, 'y': 0}, stiffness: 60, damping: damping),
      );
      ball.run(
        springTo,
        SpringToParams(to: {'x': 20, 'y': 20}, stiffness: 60, damping: damping),
      );
      final ms = everyMs(0, 1500);
      drive(b.clock, ms, <double, void Function()>{
        100: () => ball.run(
          follow,
          FollowParams(target: paddle, offset: {'x': 0, 'y': -20}, ms: 500),
        ),
        700: () => paddle.run(
          springTo,
          SpringToParams(
            to: {'x': -20, 'y': 30},
            stiffness: 60,
            damping: damping,
          ),
        ),
      });
      for (final name in ['x', 'y']) {
        final values = track(b.writer, ballNode, name, ms, {
          'x': -40,
          'y': -40,
        });
        expect(largestStep(values), lessThan(0.5), reason: name);
        expect(largestSpeedStep(values), lessThan(0.02), reason: name);
      }
      for (final time in [650.0, 900.0, 1500.0]) {
        expect(
          read(b.writer, ballNode, 'x', time, {}),
          equals(read(b.writer, paddleNode, 'x', time, {})),
        );
        expect(
          read(b.writer, ballNode, 'y', time, {}),
          equals(read(b.writer, paddleNode, 'y', time, {}) - 20),
        );
      }
    });
  });
}
