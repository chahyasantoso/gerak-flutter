import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

Start _start({
  Pose pose = const {},
  Pose speed = const {},
  bool calm = false,
}) =>
    Start(at: 0, pose: pose, speed: speed, mode: LaneMode.replace, calm: calm);

final class _NoWorld implements World {
  const _NoWorld();

  @override
  Pose poseOf(Identified element, double time) => const {};
}

void main() {
  group('shortestTarget', () {
    test('crosses boundaries along the shortest signed path', () {
      expect(shortestTarget(350, 10, 360), closeTo(370, 1e-12));
      expect(shortestTarget(10, 350, 360), closeTo(-10, 1e-12));
      expect(shortestTarget(0, 0, 360), equals(0));
    });

    test('handles multi-turn starting angles', () {
      expect(shortestTarget(730, 5, 360), closeTo(725, 1e-12));
      expect(shortestTarget(-350, 350, 360), closeTo(-370, 1e-12));
      expect(shortestTarget(710, 10, 360), closeTo(730, 1e-12));
    });

    test('breaks exact half-period ties in the positive direction', () {
      expect(shortestTarget(0, 180, 360), closeTo(180, 1e-12));
      expect(shortestTarget(0, -180, 360), closeTo(180, 1e-12));
      expect(shortestTarget(90, 270, 360), closeTo(270, 1e-12));
    });

    test('works with arbitrary positive periods such as 2 * pi', () {
      const twoPi = 2 * math.pi;
      expect(
        shortestTarget(twoPi - 0.1, 0.2, twoPi),
        closeTo(twoPi + 0.2, 1e-12),
      );
      expect(shortestTarget(0.1, twoPi - 0.2, twoPi), closeTo(-0.2, 1e-12));
    });

    test('throws $RangeError on invalid inputs', () {
      for (final bad in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(() => shortestTarget(bad, 10, 360), throwsRangeError);
        expect(() => shortestTarget(10, bad, 360), throwsRangeError);
        expect(() => shortestTarget(10, 20, bad), throwsRangeError);
      }
      expect(() => shortestTarget(10, 20, 0), throwsRangeError);
      expect(() => shortestTarget(10, 20, -360), throwsRangeError);
    });
  });

  group('springTo with wrap', () {
    late Start dialStart;

    setUp(() {
      dialStart = _start(pose: const {'rotate': 350, 'x': 0});
    });

    test('moves +20 degrees from 350 to 370 instead of -340', () {
      const params = SpringToParams(
        to: {'rotate': 10, 'x': 100},
        wrap: {'rotate': 360},
      );
      final mid = springTo(100, dialStart, params, const _NoWorld())!;
      expect(mid['rotate'], greaterThan(350));
      expect(mid['rotate'], lessThan(375));
      expect(mid['x'], greaterThan(0));

      final end = springLanding(-20, 0, const SpringOptions());
      final landed = springTo(end + 200, dialStart, params, const _NoWorld());
      // Wait for x (100px) and rotate (20deg) both to land.
      final xEnd = springLanding(-100, 0, const SpringOptions());
      final finalPose = springTo(
        math.max(end, xEnd),
        dialStart,
        params,
        const _NoWorld(),
      )!;
      expect(finalPose['rotate'], closeTo(370, 1e-9));
      expect(finalPose['x'], closeTo(100, 1e-9));
      expect(landed, isNot(equals(const {'rotate': 10.0, 'x': 100.0})));
    });

    test(
      'snaps to wrapped target under start.calm without writing opacity',
      () {
        final calmStart = _start(pose: const {'rotate': 350}, calm: true);
        const params = SpringToParams(
          to: {'rotate': 10},
          wrap: {'rotate': 360},
        );

        final pose = springTo(0, calmStart, params, const _NoWorld())!;
        expect(pose['rotate'], closeTo(370, 1e-12));
        expect(pose.containsKey('opacity'), isFalse);
        expect(springTo(1, calmStart, params, const _NoWorld()), isNull);
      },
    );

    test(
      'throws $RangeError for invalid wrap period in full and calm modes',
      () {
        for (final bad in [0.0, -360.0, double.nan, double.infinity]) {
          final params = SpringToParams(
            to: const {'rotate': 10},
            wrap: {'rotate': bad},
          );
          expect(
            () => springTo(0, dialStart, params, const _NoWorld()),
            throwsRangeError,
          );
          expect(
            () => springTo(
              0,
              _start(pose: const {'rotate': 350}, calm: true),
              params,
              const _NoWorld(),
            ),
            throwsRangeError,
          );
        }
      },
    );
  });

  group('easeTo with wrap', () {
    late Start dialStart;

    setUp(() {
      dialStart = _start(pose: const {'rotate': 350, 'x': 0});
    });

    test('eases across 360 midpoint and lands on 370 at u == 1', () {
      const params = EaseToParams(
        to: {'rotate': 10, 'x': 100},
        ms: 400,
        ease: Eases.linear,
        wrap: {'rotate': 360},
      );

      final mid = easeTo(200, dialStart, params, const _NoWorld())!;
      expect(mid['rotate'], closeTo(360, 1e-12));
      expect(mid['x'], closeTo(50, 1e-12));

      final end = easeTo(400, dialStart, params, const _NoWorld())!;
      expect(end['rotate'], closeTo(370, 1e-12));
      expect(end['x'], closeTo(100, 1e-12));

      expect(easeTo(401, dialStart, params, const _NoWorld()), isNull);
    });

    test('throws $RangeError for invalid wrap period', () {
      for (final bad in [0.0, -360.0, double.nan, double.infinity]) {
        final params = EaseToParams(
          to: const {'rotate': 10},
          ms: 300,
          wrap: {'rotate': bad},
        );
        expect(
          () => easeTo(0, dialStart, params, const _NoWorld()),
          throwsRangeError,
        );
      }
    });
  });
}
