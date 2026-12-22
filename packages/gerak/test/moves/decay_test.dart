import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

Start _start({
  Pose pose = const {},
  Pose speed = const {},
  LaneMode mode = LaneMode.replace,
  bool calm = false,
}) => Start(at: 0, pose: pose, speed: speed, mode: mode, calm: calm);

final class _NoWorld implements World {
  const _NoWorld();

  @override
  Pose poseOf(Identified element, double time) => const {};
}

MotionInputs _decayScene<N>(MotionScene<N> scene) {
  final engine = scene.engine;
  final card = engine.element(scene.node('card'), const {'x': 0, 'y': 0});
  return {
    'fling': () {
      card.run(
        decay,
        const DecayParams(keys: ['x', 'y'], speed: {'x': 1200, 'y': -600}),
      );
    },
    'flingFast': () {
      card.run(
        decay,
        const DecayParams(keys: ['x'], rate: decayRateFast, speed: {'x': -900}),
      );
    },
  };
}

MotionInputs _snapScene<N>(MotionScene<N> scene) {
  final engine = scene.engine;
  final pager = engine.element(scene.node('pager'), const {'x': 0});
  final dial = engine.element(scene.node('dial'), const {'rotate': 350});
  return {
    'snapPage': () {
      pager.run(
        snapTo,
        SnapToParams(key: 'x', points: const [0, 300, 600, 900], speed: 900),
      );
    },
    'snapDial': () {
      dial.run(
        snapTo,
        SnapToParams(
          key: 'rotate',
          points: const [0, 90, 180, 270],
          speed: 120,
          wrap: 360,
        ),
      );
    },
  };
}

void main() {
  group('decay math', () {
    group('projectedEnd', () {
      test('computes closed-form asymptotic landing from speed and rate', () {
        final kNormal = -1000 * math.log(decayRateNormal);
        final kFast = -1000 * math.log(decayRateFast);

        expect(
          projectedEnd(from: 100, speed: 1000),
          closeTo(100 + 1000 / kNormal, 1e-12),
        );
        expect(
          projectedEnd(from: 100, speed: -500, rate: decayRateFast),
          closeTo(100 - 500 / kFast, 1e-12),
        );
        expect(projectedEnd(from: 42, speed: 0), equals(42));
      });

      test('throws $RangeError on invalid inputs', () {
        expect(
          () => projectedEnd(from: double.nan, speed: 10),
          throwsRangeError,
        );
        expect(
          () => projectedEnd(from: 0, speed: double.infinity),
          throwsRangeError,
        );
        expect(
          () => projectedEnd(from: 0, speed: 10, rate: 0),
          throwsRangeError,
        );
        expect(
          () => projectedEnd(from: 0, speed: 10, rate: 1),
          throwsRangeError,
        );
        expect(
          () => projectedEnd(from: 0, speed: 10, rate: -0.5),
          throwsRangeError,
        );
      });
    });

    group('decayPosition', () {
      test('returns exact from at ms == 0 and converges monotonically to projectedEnd', () {
        const from = 25.0;
        const speed = 800.0;
        final limit = projectedEnd(from: from, speed: speed);

        expect(decayPosition(from: from, speed: speed, ms: 0), equals(from));

        var prev = from;
        for (final ms in [16.0, 50.0, 200.0, 600.0, 1500.0, 5000.0]) {
          final current = decayPosition(from: from, speed: speed, ms: ms);
          expect(current, greaterThan(prev));
          expect(current, lessThan(limit));
          prev = current;
        }
        expect(
          decayPosition(from: from, speed: speed, ms: 10000),
          closeTo(limit, 1e-3),
        );
      });

      test('time derivative matches decaySpeed in units per second', () {
        const from = 10.0;
        const speed = 1200.0;
        const epsMs = 1e-4;

        for (final ms in [10.0, 120.0, 450.0, 900.0]) {
          final pMinus = decayPosition(
            from: from,
            speed: speed,
            ms: ms - epsMs,
          );
          final pPlus = decayPosition(from: from, speed: speed, ms: ms + epsMs);
          final numericalSpeed = (pPlus - pMinus) / (2 * epsMs / 1000);
          final analyticSpeed = decaySpeed(speed: speed, ms: ms);
          expect(numericalSpeed, closeTo(analyticSpeed, 1e-4));
        }
      });

      test('throws $RangeError on negative ms or invalid params', () {
        expect(
          () => decayPosition(from: 0, speed: 100, ms: -1),
          throwsRangeError,
        );
        expect(
          () => decayPosition(from: 0, speed: 100, ms: double.nan),
          throwsRangeError,
        );
        expect(
          () => decayPosition(from: 0, speed: 100, ms: 10, rate: 1.0),
          throwsRangeError,
        );
      });
    });

    group('decaySpeed', () {
      test('matches speed * pow(rate, ms) and preserves sign', () {
        expect(decaySpeed(speed: -500, ms: 0), equals(-500));
        expect(
          decaySpeed(speed: 1000, ms: 100, rate: decayRateFast),
          closeTo(1000 * math.pow(decayRateFast, 100), 1e-12),
        );
        expect(
          decaySpeed(speed: -800, ms: 250, rate: decayRateNormal),
          closeTo(-800 * math.pow(decayRateNormal, 250), 1e-12),
        );
      });

      test('throws $RangeError on invalid inputs', () {
        expect(() => decaySpeed(speed: double.nan, ms: 10), throwsRangeError);
        expect(() => decaySpeed(speed: 100, ms: -0.1), throwsRangeError);
        expect(() => decaySpeed(speed: 100, ms: 10, rate: 0), throwsRangeError);
      });
    });

    group('decayDuration', () {
      test(
        'returns 0 when |speed| <= restSpeed and exact cutoff time otherwise',
        () {
          expect(decayDuration(0), equals(0.0));
          expect(decayDuration(decayRestSpeed), equals(0.0));
          expect(decayDuration(-decayRestSpeed), equals(0.0));

          const speed = 1500.0;
          final duration = decayDuration(speed, rate: decayRateNormal);
          expect(duration, greaterThan(0));
          expect(
            decaySpeed(speed: speed, ms: duration, rate: decayRateNormal).abs(),
            closeTo(decayRestSpeed, 1e-9),
          );
          expect(decayDuration(-speed), closeTo(duration, 1e-12));
        },
      );

      test('throws $RangeError on invalid inputs', () {
        expect(() => decayDuration(double.infinity), throwsRangeError);
        expect(() => decayDuration(100, rate: 1), throwsRangeError);
        expect(() => decayDuration(100, restSpeed: 0), throwsRangeError);
        expect(() => decayDuration(100, restSpeed: -1), throwsRangeError);
      });
    });

    group('nearestPoint', () {
      test('returns closest point and breaks ties to earliest entry', () {
        expect(nearestPoint(140, const [0, 100, 200, 300]), equals(100));
        expect(nearestPoint(160, const [0, 100, 200, 300]), equals(200));
        // Tie between 100 and 200 -> earliest wins.
        expect(nearestPoint(150, const [200, 100]), equals(200));
        expect(nearestPoint(150, const [100, 200]), equals(100));
      });

      test('validates projected, non-empty points, and all point entries', () {
        expect(() => nearestPoint(double.nan, const [0, 10]), throwsRangeError);
        expect(() => nearestPoint(0, const []), throwsArgumentError);
        expect(
          () => nearestPoint(0, const [0, double.infinity]),
          throwsRangeError,
        );
      });
    });
  });

  group('decay move', () {
    late ManualClock clock;
    late CollectingWriter<String> writer;
    late Engine<String> engine;

    setUp(() {
      clock = ManualClock(0);
      writer = CollectingWriter<String>(clock);
      engine = createEngine<String>(clock: clock, writer: writer);
    });

    test('inherits start.speed or uses explicit speed override', () {
      final start = _start(pose: const {'x': 10}, speed: const {'x': 600});
      const inherited = DecayParams(keys: ['x']);
      const overridden = DecayParams(keys: ['x'], speed: {'x': -400});

      expect(
        decay(100, start, inherited, const _NoWorld())!['x'],
        closeTo(decayPosition(from: 10, speed: 600, ms: 100), 1e-12),
      );
      expect(
        decay(100, start, overridden, const _NoWorld())!['x'],
        closeTo(decayPosition(from: 10, speed: -400, ms: 100), 1e-12),
      );
    });

    test('holds exact end position without jumping to projectedEnd and lets engine sleep', () {
      final start = _start(pose: const {'x': 0}, speed: const {'x': 1000});
      const params = DecayParams(keys: ['x'], rate: decayRateFast);
      final end = decayDuration(1000, rate: decayRateFast);
      final endPos = decayPosition(
        from: 0,
        speed: 1000,
        ms: end,
        rate: decayRateFast,
      );
      final projected = projectedEnd(from: 0, speed: 1000, rate: decayRateFast);

      final atEnd = decay(end, start, params, const _NoWorld())!;
      final hold = decay(end + 0.5, start, params, const _NoWorld())!;
      expect(atEnd['x'], closeTo(endPos, 1e-12));
      expect(hold['x'], closeTo(endPos, 1e-12));
      expect(atEnd['x'], lessThan(projected));
      expect(decay(end + 1, start, params, const _NoWorld()), isNull);

      final el = engine.element('list', const {'x': 0});
      el.run(
        decay,
        const DecayParams(keys: ['x'], rate: decayRateFast, speed: {'x': 1000}),
      );
      clock.step(end + 100);
      expect(el.runs().single.state, RunStatus.ended);
      expect(clock.pending(), isFalse);
      expect(writer.poseAt('list', clock.now())!['x'], closeTo(endPos, 1e-6));
    });

    test(
      'stops immediately in place under start.calm without writing opacity',
      () {
        final start = _start(
          pose: const {'x': 45},
          speed: const {'x': 900},
          calm: true,
        );
        const params = DecayParams(keys: ['x', 'scale']);

        final atStart = decay(0, start, params, const _NoWorld());
        expect(atStart, equals(const {'x': 45.0, 'scale': 1.0}));
        expect(atStart!.containsKey('opacity'), isFalse);
        expect(decay(0.5, start, params, const _NoWorld()), equals(atStart));
        expect(decay(1, start, params, const _NoWorld()), isNull);
      },
    );

    test('passes checkMotion cleanly at 30 and 60 fps with zero jumps', () {
      final report = checkMotion(
        _decayScene,
        parseMotionScript(
          '{"bursts": [[{"call": "fling"}], [{"call": "flingFast"}]], "settle": 5000}',
        ),
      );
      expect(report.clean, isTrue, reason: '$report');
      expect(report.jumps, isEmpty);
    });

    test('validates keys, rate, restSpeed, and speed', () {
      final start = _start();
      expect(
        () => decay(0, start, const DecayParams(keys: []), const _NoWorld()),
        throwsArgumentError,
      );
      expect(
        () => decay(
          0,
          start,
          const DecayParams(keys: ['x'], rate: 1),
          const _NoWorld(),
        ),
        throwsRangeError,
      );
      expect(
        () => decay(
          0,
          start,
          const DecayParams(keys: ['x'], restSpeed: 0),
          const _NoWorld(),
        ),
        throwsRangeError,
      );
      expect(
        () => decay(
          0,
          start,
          const DecayParams(keys: ['x'], speed: {'x': double.nan}),
          const _NoWorld(),
        ),
        throwsRangeError,
      );
    });
  });

  group('resolveSnapTarget', () {
    test('resolves SnapPoints and SnapRule with and without wrap', () {
      expect(
        resolveSnapTarget(const SnapPoints([0, 100, 200]), 140),
        equals(100),
      );
      expect(
        resolveSnapTarget(SnapRule((p) => (p / 50).round() * 50), 130),
        equals(150),
      );
      expect(
        resolveSnapTarget(const SnapPoints([0, 90, 180, 270]), 355, wrap: 360),
        equals(360),
      );
      expect(
        resolveSnapTarget(SnapRule((_) => 10), 350, wrap: 360),
        equals(370),
      );
    });

    test(
      'validates projected, wrap, empty points, and non-finite rule output',
      () {
        expect(
          () => resolveSnapTarget(const SnapPoints([0]), double.nan),
          throwsRangeError,
        );
        expect(
          () => resolveSnapTarget(const SnapPoints([0]), 10, wrap: 0),
          throwsRangeError,
        );
        expect(
          () => resolveSnapTarget(const SnapPoints([]), 10, wrap: 360),
          throwsArgumentError,
        );
        expect(
          () => resolveSnapTarget(
            const SnapPoints([double.infinity]),
            10,
            wrap: 360,
          ),
          throwsRangeError,
        );
        expect(
          () => resolveSnapTarget(SnapRule((_) => double.nan), 10),
          throwsRangeError,
        );
      },
    );
  });

  group('snapTo move', () {
    late Start origin;
    late SpringOptions customSpring;

    setUp(() {
      origin = _start(pose: const {'x': 0}, speed: const {'x': 900});
      customSpring = SpringOptions.feel(ms: 350, bounce: 0.2);
    });

    test('supports points list, snap rule, and const SnapToParams.target', () {
      final projected = projectedEnd(from: 0, speed: 900);
      final expectedGoal = nearestPoint(projected, const [0, 300, 600, 900]);

      final withPoints = SnapToParams(
        key: 'x',
        points: const [0, 300, 600, 900],
      );
      final withRule = SnapToParams(
        key: 'x',
        snap: (p) => nearestPoint(p, const [0, 300, 600, 900]),
      );
      const withTarget = SnapToParams.target(
        key: 'x',
        target: SnapPoints([0, 300, 600, 900]),
      );

      for (final t in [0.0, 50.0, 200.0]) {
        final a = snapTo(t, origin, withPoints, const _NoWorld());
        final b = snapTo(t, origin, withRule, const _NoWorld());
        final c = snapTo(t, origin, withTarget, const _NoWorld());
        expect(a, equals(b));
        expect(a, equals(c));
      }

      final end = springLanding(-expectedGoal, 900, const SpringOptions());
      expect(
        snapTo(end, origin, withTarget, const _NoWorld()),
        equals({'x': expectedGoal}),
      );
      expect(snapTo(end + 1, origin, withTarget, const _NoWorld()), isNull);
    });

    test('preserves start speed and honors spring token plus stiffness/damping overrides', () {
      final withToken = SnapToParams(
        key: 'x',
        points: const [0, 300, 600],
        spring: customSpring,
      );
      final withRaw = SnapToParams(
        key: 'x',
        points: const [0, 300, 600],
        stiffness: customSpring.stiffness,
        damping: customSpring.damping,
      );
      expect(
        snapTo(60, origin, withToken, const _NoWorld()),
        equals(snapTo(60, origin, withRaw, const _NoWorld())),
      );

      final overridden = SnapToParams(
        key: 'x',
        points: const [0, 300, 600],
        spring: customSpring,
        stiffness: 600,
      );
      final expectedOverridden = SnapToParams(
        key: 'x',
        points: const [0, 300, 600],
        stiffness: 600,
        damping: customSpring.damping,
      );
      expect(
        snapTo(60, origin, overridden, const _NoWorld()),
        equals(snapTo(60, origin, expectedOverridden, const _NoWorld())),
      );
    });

    test('wraps dial targets along the shortest turn', () {
      final dialStart = _start(
        pose: const {'rotate': 350},
        speed: const {'rotate': 80},
      );
      final params = SnapToParams(
        key: 'rotate',
        points: const [0, 90, 180, 270],
        wrap: 360,
      );
      // Projected end from 350 with speed 80 is ~390, closest wrapped detent is 360.
      final mid = snapTo(80, dialStart, params, const _NoWorld())!['rotate']!;
      expect(mid, greaterThan(350));
      final calmPose = snapTo(
        0,
        _start(
          pose: const {'rotate': 350},
          speed: const {'rotate': 80},
          calm: true,
        ),
        params,
        const _NoWorld(),
      )!;
      expect(calmPose['rotate'], equals(360));
      expect(calmPose.containsKey('opacity'), isFalse);
    });

    test('snaps directly to resolved goal under start.calm without writing opacity', () {
      final calmStart = _start(
        pose: const {'x': 10},
        speed: const {'x': 900},
        calm: true,
      );
      final params = SnapToParams(key: 'x', points: const [0, 300, 600]);
      final expected = nearestPoint(projectedEnd(from: 10, speed: 900), const [
        0,
        300,
        600,
      ]);

      final pose = snapTo(0, calmStart, params, const _NoWorld())!;
      expect(pose, equals({'x': expected}));
      expect(pose.containsKey('opacity'), isFalse);
      expect(snapTo(1, calmStart, params, const _NoWorld()), isNull);
    });

    test('passes checkMotion cleanly in full and reduced policies', () {
      final script = parseMotionScript(
        '{"bursts": [[{"call": "snapPage"}], [{"call": "snapDial"}]], "settle": 3000}',
      );
      final fullReport = checkMotion(_snapScene, script);
      expect(fullReport.clean, isTrue, reason: '$fullReport');
      expect(fullReport.jumps, isEmpty);

      final reducedReport = checkMotion(
        _snapScene,
        script,
        policy: MotionPolicy.reduced,
      );
      expect(reducedReport.clean, isTrue, reason: '$reducedReport');
      expect(reducedReport.jumps, isEmpty);
    });

    test('validates SnapToParams target exclusivity and numeric bounds', () {
      expect(() => SnapToParams(key: 'x'), throwsArgumentError);
      expect(
        () => SnapToParams(key: 'x', points: const [0], snap: (p) => p),
        throwsArgumentError,
      );
      expect(
        () => SnapToParams(
          key: 'x',
          points: const [0],
          target: const SnapPoints([0]),
        ),
        throwsArgumentError,
      );
      expect(
        () => snapTo(
          0,
          origin,
          SnapToParams(key: 'x', points: const [0], stiffness: 0),
          const _NoWorld(),
        ),
        throwsRangeError,
      );
      expect(
        () => snapTo(
          0,
          origin,
          SnapToParams(key: 'x', points: const [0], rate: 0),
          const _NoWorld(),
        ),
        throwsRangeError,
      );
      expect(
        () => snapTo(
          0,
          origin,
          SnapToParams(key: 'x', points: const [0], wrap: -360),
          const _NoWorld(),
        ),
        throwsRangeError,
      );
      expect(
        () => snapTo(
          0,
          origin,
          SnapToParams(key: 'x', points: const [0], speed: double.nan),
          const _NoWorld(),
        ),
        throwsRangeError,
      );
    });
  });
}
