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

MotionInputs _calmMotion<N>(MotionScene<N> scene) {
  final engine = scene.engine;
  final box = engine.element(scene.node('box'), const {'x': 0, 'y': 0});
  final badge = engine.element(scene.node('badge'), const {'x': 0, 'y': 0});
  return {
    'move': () {
      box.run(springTo, const SpringToParams(to: {'x': 240}));
      box.run(arc, const ArcParams(to: {'x': 240}, ms: 400, height: 80));
      badge.run(kick, const KickParams(speed: {'x': 500}));
      badge.run(shift, const ShiftParams(x: 120, y: -60));
    },
  };
}

void main() {
  group('calm built-in moves', () {
    late ManualClock clock;
    late CollectingWriter<String> writer;
    late Engine<String> engine;

    setUp(() {
      clock = ManualClock(0);
      writer = CollectingWriter<String>(clock);
      engine = createEngine<String>(
        clock: clock,
        writer: writer,
        policy: MotionPolicy.reduced,
      );
    });

    group('springTo', () {
      test('snaps to target on t=0, ends at t>=1, and omits opacity', () {
        final start = _start(pose: const {'x': 0}, calm: true);
        const params = SpringToParams(to: {'x': 120});
        final atStart = springTo(0, start, params, const _NoWorld());
        expect(atStart, equals(const {'x': 120.0}));
        expect(atStart!.containsKey('opacity'), isFalse);
        expect(springTo(0.5, start, params, const _NoWorld()), atStart);
        expect(springTo(1, start, params, const _NoWorld()), isNull);
      });

      test('auto-cuts in engine when reduced motion snaps pose', () {
        final el = engine.element('card', const {'x': 0, 'opacity': 1});
        el.run(springTo, const SpringToParams(to: {'x': 200}));
        clock.step(16);
        expect(writer.cuts.map((c) => c.node), contains('card'));
        final pose = writer.poseAt('card', clock.now())!;
        expect(pose['x'], equals(200));
        expect(pose['opacity'], equals(1));
      });

      test('still throws $RangeError for invalid params when calm', () {
        final start = _start(calm: true);
        expect(
          () => springTo(
            0,
            start,
            const SpringToParams(to: {'x': 10}, stiffness: 0),
            const _NoWorld(),
          ),
          throwsRangeError,
        );
      });
    });

    group('kick', () {
      test('ends immediately without altering pose', () {
        final el = engine.element('plate', const {'scale': 1});
        el.run(kick, const KickParams(speed: {'scale': -2}));
        clock.step(16);
        expect(el.runs(), isEmpty);
        expect(writer.poseAt('plate', clock.now()), equals(const {'scale': 1}));
      });

      test('still throws $RangeError for invalid params when calm', () {
        final start = _start(calm: true);
        expect(
          () => kick(
            0,
            start,
            const KickParams(speed: {'x': double.nan}),
            const _NoWorld(),
          ),
          throwsRangeError,
        );
      });
    });

    group('shift', () {
      test('snaps shifted keys straight to zero and ends at t>=1', () {
        final start = _start(pose: const {'x': 5, 'y': -3}, calm: true);
        const params = ShiftParams(x: 40, y: -20);
        expect(
          shift(0, start, params, const _NoWorld()),
          equals(const {'x': 0.0, 'y': 0.0}),
        );
        expect(shift(1, start, params, const _NoWorld()), isNull);

        const xOnly = ShiftParams(x: 40);
        expect(
          shift(0, start, xOnly, const _NoWorld()),
          equals(const {'x': 0.0}),
        );
      });

      test('still throws $RangeError for invalid params when calm', () {
        final start = _start(calm: true);
        expect(
          () => shift(
            0,
            start,
            const ShiftParams(x: 10, damping: -1),
            const _NoWorld(),
          ),
          throwsRangeError,
        );
      });
    });

    group('arc', () {
      test('snaps to target plus y, ends at t>=1, and omits opacity', () {
        final start = _start(pose: const {'x': 0, 'y': 25}, calm: true);
        const params = ArcParams(to: {'x': 150}, ms: 400, height: 80);
        final pose = arc(0, start, params, const _NoWorld());
        expect(pose, equals(const {'x': 150.0, 'y': 25.0}));
        expect(pose!.containsKey('opacity'), isFalse);
        expect(arc(1, start, params, const _NoWorld()), isNull);
      });

      test('still throws $RangeError for invalid params when calm', () {
        final start = _start(calm: true);
        expect(
          () => arc(
            0,
            start,
            const ArcParams(to: {'x': 10}, ms: 0, height: 40),
            const _NoWorld(),
          ),
          throwsRangeError,
        );
      });
    });

    group('oscillate', () {
      test('ends immediately and lets engine sleep', () {
        final el = engine.element('bell', const {'rotate': 0});
        el.run(oscillate, const OscillateParams(by: {'rotate': 12}, ms: 500));
        clock.step(16);
        expect(el.runs(), isEmpty);
        expect(clock.pending(), isFalse);
      });

      test('still throws $RangeError for invalid params when calm', () {
        final start = _start(calm: true);
        expect(
          () => oscillate(
            0,
            start,
            const OscillateParams(by: {'rotate': 5}, ms: -100),
            const _NoWorld(),
          ),
          throwsRangeError,
        );
      });
    });

    group('loop', () {
      test('holds wrapped move first frame when calm', () {
        final wave = Move<void>((t, _, _, _) => {'x': t}, name: 'wave');
        final looped = loop(wave, ms: 400);
        final start = _start(pose: const {'x': 10}, calm: true);
        expect(
          looped(0, start, null, const _NoWorld()),
          equals(const {'x': 0}),
        );
        expect(
          looped(250, start, null, const _NoWorld()),
          equals(const {'x': 0}),
        );
      });

      test('falls back to start.pose when wrapped move returns null', () {
        final empty = Move<void>((_, _, _, _) => null, name: 'empty');
        final looped = loop(empty, ms: 400);
        final start = _start(pose: const {'x': 42}, calm: true);
        expect(
          looped(100, start, null, const _NoWorld()),
          equals(const {'x': 42}),
        );
      });
    });

    group('live policy transitions', () {
      test('stops running oscillate when flipped full -> reduced', () {
        final fullEngine = createEngine<String>(
          clock: clock,
          writer: writer,
          policy: MotionPolicy.full,
        );
        final el = fullEngine.element('bell', const {'rotate': 0});
        el.run(oscillate, const OscillateParams(by: {'rotate': 20}, ms: 400));
        clock.step(100);
        expect(el.runs().single.state, RunStatus.running);

        fullEngine.policy = MotionPolicy.reduced;
        clock.step(16);
        expect(el.runs().single.state, RunStatus.ended);
        expect(clock.pending(), isFalse);
        final stoppedAt = writer.poseAt('bell', clock.now())!['rotate']!;
        clock.step(200);
        expect(
          writer.poseAt('bell', clock.now())!['rotate'],
          equals(stoppedAt),
        );
      });

      test('freezes running loop on full -> reduced and resumes on reduced -> full', () {
        final fullEngine = createEngine<String>(
          clock: clock,
          writer: writer,
          policy: MotionPolicy.full,
        );
        final wave = Move<void>(
          (t, start, _, _) => {'x': (start.pose['x'] ?? 0) + t / 10},
        );
        final el = fullEngine.element('dot', const {'x': 0});
        el.run(loop(wave, ms: 500), null);
        clock.step(100);
        final pausedAt = writer.poseAt('dot', clock.now())!['x']!;
        expect(pausedAt, greaterThan(0));

        fullEngine.policy = MotionPolicy.reduced;
        clock.step(150);
        final heldAt = writer.poseAt('dot', clock.now())!['x']!;
        expect(heldAt, closeTo(pausedAt, 0.01));

        fullEngine.policy = MotionPolicy.full;
        clock.step(100);
        final resumedAt = writer.poseAt('dot', clock.now())!['x']!;
        expect(resumedAt, greaterThan(heldAt));
      });
    });

    group('checkMotion', () {
      test('reports clean with zero false jumps under reduced policy', () {
        final report = checkMotion(
          _calmMotion,
          parseMotionScript('{"bursts": [[{"call": "move"}]], "settle": 1000}'),
          policy: MotionPolicy.reduced,
        );
        expect(report.clean, isTrue, reason: '$report');
        expect(report.jumps, isEmpty);
      });
    });
  });
}
