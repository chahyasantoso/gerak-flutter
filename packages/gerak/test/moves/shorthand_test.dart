import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

MotionInputs _shorthandScene<N>(MotionScene<N> scene) {
  final engine = scene.engine;
  final card = engine.element(scene.node('card'), const {
    'x': 0,
    'y': 0,
    'opacity': 1,
    'rotate': 0,
  });
  return {
    'spring': () {
      card.springTo(pose(x: 120, opacity: 0.8), stiffness: 220, damping: 24);
    },
    'ease': () {
      card.easeTo(pose(x: 0, opacity: 1), ms: 240, ease: Eases.cubicOut);
    },
    'kick': () {
      card.kick(pose(x: 400), rest: pose(x: 0), stiffness: 200, damping: 20);
    },
    'shift': () {
      card.cut();
      card.shift(x: 24, y: -12, stiffness: 200, damping: 22);
    },
    'snap': () {
      card.snapTo(
        key: PoseKey.rotate,
        points: const [0, 90, 180, 270],
        speed: 180,
        wrap: 360,
      );
    },
    'decay': () {
      card.decay(
        keys: const [PoseKey.x, PoseKey.y],
        rate: decayRateFast,
        speed: pose(x: 600, y: -300),
      );
    },
  };
}

void main() {
  group('ElementMotionShortcuts', () {
    late ManualClock clockA;
    late CollectingWriter<String> writerA;
    late Engine<String> engineA;
    late Element<String> elA;

    late ManualClock clockB;
    late CollectingWriter<String> writerB;
    late Engine<String> engineB;
    late Element<String> elB;

    setUp(() {
      clockA = ManualClock(0);
      writerA = CollectingWriter<String>(clockA);
      engineA = createEngine<String>(clock: clockA, writer: writerA);
      elA = engineA.element('card', const {
        'x': 0,
        'y': 0,
        'rotate': 0,
        'opacity': 1,
      });

      clockB = ManualClock(0);
      writerB = CollectingWriter<String>(clockB);
      engineB = createEngine<String>(clock: clockB, writer: writerB);
      elB = engineB.element('card', const {
        'x': 0,
        'y': 0,
        'rotate': 0,
        'opacity': 1,
      });
    });

    test('springTo matches element.run(springTo, ...) with num parameters', () {
      const token = SpringOptions(stiffness: 240, damping: 24);
      final runA = elA.springTo(
        const {'x': 120, 'rotate': 10},
        spring: token,
        stiffness: 300,
        damping: 28,
        wrap: const {'rotate': 360},
      );
      final runB = elB.run(
        springTo,
        const SpringToParams(
          to: {'x': 120, 'rotate': 10},
          spring: token,
          stiffness: 300,
          damping: 28,
          wrap: {'rotate': 360},
        ),
      );

      expect(runA.lands, equals(runB.lands));
      expect(runA.settles, equals(runB.settles));
      for (final dt in [16.0, 50.0, 120.0, 500.0]) {
        clockA.step(dt);
        clockB.step(dt);
        expect(
          writerA.poseAt('card', clockA.now()),
          equals(writerB.poseAt('card', clockB.now())),
        );
      }
    });

    test('easeTo matches element.run(easeTo, ...) with int ms and wrap', () {
      final runA = elA.easeTo(
        const {'x': 200, 'rotate': 350},
        ms: 300,
        ease: Eases.cubicOut,
        wrap: const {'rotate': 360},
      );
      final runB = elB.run(
        easeTo,
        const EaseToParams(
          to: {'x': 200, 'rotate': 350},
          ms: 300,
          ease: Eases.cubicOut,
          wrap: {'rotate': 360},
        ),
      );

      expect(runA.lands, equals(runB.lands));
      for (final dt in [16.0, 100.0, 184.0, 100.0]) {
        clockA.step(dt);
        clockB.step(dt);
        expect(
          writerA.poseAt('card', clockA.now()),
          equals(writerB.poseAt('card', clockB.now())),
        );
      }
    });

    test('kick matches element.run(kick, ...) with rest and num tuning', () {
      elA.kick(
        const {'x': 500},
        rest: const {'x': 20},
        stiffness: 220,
        damping: 18,
      );
      elB.run(
        kick,
        const KickParams(
          speed: {'x': 500},
          rest: {'x': 20},
          stiffness: 220,
          damping: 18,
        ),
      );

      for (final dt in [16.0, 60.0, 180.0, 600.0]) {
        clockA.step(dt);
        clockB.step(dt);
        expect(
          writerA.poseAt('card', clockA.now()),
          equals(writerB.poseAt('card', clockB.now())),
        );
      }
    });

    test('shift matches element.run(shift, ...) with int x and y', () {
      elA.shift(x: 40, y: -20, stiffness: 190, damping: 22);
      elB.run(
        shift,
        const ShiftParams(x: 40, y: -20, stiffness: 190, damping: 22),
      );

      for (final dt in [16.0, 60.0, 200.0, 600.0]) {
        clockA.step(dt);
        clockB.step(dt);
        expect(
          writerA.poseAt('card', clockA.now()),
          equals(writerB.poseAt('card', clockB.now())),
        );
      }
    });

    test('snapTo matches element.run(snapTo, ...) with List<num> points and snap rule', () {
      elA.snapTo(
        key: 'x',
        points: const [0, 100, 200, 300],
        speed: 650,
        stiffness: 200,
        damping: 24,
      );
      elB.run(
        snapTo,
        SnapToParams(
          key: 'x',
          points: const [0, 100, 200, 300],
          speed: 650,
          stiffness: 200,
          damping: 24,
        ),
      );

      for (final dt in [16.0, 80.0, 250.0, 600.0]) {
        clockA.step(dt);
        clockB.step(dt);
        expect(
          writerA.poseAt('card', clockA.now()),
          equals(writerB.poseAt('card', clockB.now())),
        );
      }

      elA.snapTo(
        key: 'rotate',
        snap: (p) => (p / 90).round() * 90,
        speed: 200,
        wrap: 360,
      );
      elB.run(
        snapTo,
        SnapToParams(
          key: 'rotate',
          snap: (p) => (p / 90).round() * 90,
          speed: 200,
          wrap: 360,
        ),
      );

      for (final dt in [16.0, 100.0, 400.0]) {
        clockA.step(dt);
        clockB.step(dt);
        expect(
          writerA.poseAt('card', clockA.now()),
          equals(writerB.poseAt('card', clockB.now())),
        );
      }
    });

    test(
      'decay matches element.run(decay, ...) with num rate and restSpeed',
      () {
        elA.decay(
          keys: const ['x', 'y'],
          rate: decayRateFast,
          restSpeed: 1,
          speed: const {'x': 900, 'y': -450},
        );
        elB.run(
          decay,
          const DecayParams(
            keys: ['x', 'y'],
            rate: decayRateFast,
            restSpeed: 1,
            speed: {'x': 900, 'y': -450},
          ),
        );

        for (final dt in [16.0, 80.0, 250.0, 800.0]) {
          clockA.step(dt);
          clockB.step(dt);
          expect(
            writerA.poseAt('card', clockA.now()),
            equals(writerB.poseAt('card', clockB.now())),
          );
        }
      },
    );

    test('onCall and replay observe identical RunCalls to element.run', () {
      final recClockA = ManualClock(0);
      final recWriterA = CollectingWriter<String>(recClockA);
      final recEngineA = createEngine<String>(
        clock: recClockA,
        writer: recWriterA,
      );
      final callsA = <Call<String>>[];
      recEngineA.onCall(callsA.add);
      final recordedA = record(recEngineA);
      final cardA = recEngineA.element('card', const {'x': 0, 'opacity': 1});

      final recClockB = ManualClock(0);
      final recWriterB = CollectingWriter<String>(recClockB);
      final recEngineB = createEngine<String>(
        clock: recClockB,
        writer: recWriterB,
      );
      final callsB = <Call<String>>[];
      recEngineB.onCall(callsB.add);
      final recordedB = record(recEngineB);
      final cardB = recEngineB.element('card', const {'x': 0, 'opacity': 1});

      cardA.lane('overlay', mode: LaneMode.add);
      cardB.lane('overlay', mode: LaneMode.add);

      cardA.springTo(const {'x': 100}, lane: 'overlay', at: 20);
      cardB.run(
        springTo,
        const SpringToParams(to: {'x': 100}),
        lane: 'overlay',
        at: 20,
      );

      recClockA.step(40);
      recClockB.step(40);

      cardA.easeTo(const {'opacity': 0.5}, ms: 200);
      cardB.run(easeTo, const EaseToParams(to: {'opacity': 0.5}, ms: 200));

      recClockA.step(300);
      recClockB.step(300);

      recordedA.stop();
      recordedB.stop();

      final runCallsA = callsA.whereType<RunCall<String>>().toList();
      final runCallsB = callsB.whereType<RunCall<String>>().toList();
      expect(runCallsA.length, equals(2));
      expect(runCallsB.length, equals(2));
      for (var i = 0; i < runCallsA.length; i++) {
        expect(runCallsA[i].time, equals(runCallsB[i].time));
        expect(runCallsA[i].lane, equals(runCallsB[i].lane));
        expect(runCallsA[i].at, equals(runCallsB[i].at));
        expect(
          runCallsA[i].bound(<P>(move, _) => move.name),
          equals(runCallsB[i].bound(<P>(move, _) => move.name)),
        );
      }

      const times = [0.0, 16.0, 40.0, 100.0, 240.0, 500.0];
      final replayClockA = ManualClock(0);
      final replayWriterA = CollectingWriter<String>(replayClockA);
      replay(
        recordedA.calls,
        clock: replayClockA,
        writer: replayWriterA,
        times: times,
      );

      final replayClockB = ManualClock(0);
      final replayWriterB = CollectingWriter<String>(replayClockB);
      replay(
        recordedB.calls,
        clock: replayClockB,
        writer: replayWriterB,
        times: times,
      );

      for (final t in times) {
        expect(
          replayWriterA.poseAt('card', t),
          equals(replayWriterB.poseAt('card', t)),
        );
      }
    });

    test('passes checkMotion cleanly across all 6 shorthand moves', () {
      final report = checkMotion(
        _shorthandScene,
        parseMotionScript(
          '{"bursts": ['
          '[{"call": "spring"}, {"call": "ease"}],'
          '[{"call": "kick"}, {"call": "shift"}],'
          '[{"call": "snap"}],'
          '[{"call": "decay"}]'
          '], "settle": 4000}',
        ),
      );
      expect(report.clean, isTrue, reason: '$report');
      expect(report.jumps, isEmpty);
    });
  });
}
