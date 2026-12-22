import 'dart:convert';
import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

final class _CalmSlideParams {
  final Pose to;
  final double ms;
  const _CalmSlideParams({required this.to, required this.ms});
}

Pose? _calmSlideFn(double t, Start start, _CalmSlideParams params, World _) {
  if (start.calm) {
    return t <= 0 ? Pose.of(params.to) : null;
  }
  if (t > params.ms) return null;
  final u = t / params.ms;
  return {
    for (final MapEntry(key: name, value: target) in params.to.entries)
      name:
          (start.pose[name] ?? identity(name)) +
          (target - (start.pose[name] ?? identity(name))) * u,
  };
}

const Move<_CalmSlideParams> _calmSlide = Move(_calmSlideFn, name: 'calmSlide');

Pose? _calmAmbientFn(double t, Start start, double amplitude, World _) {
  if (start.calm) return null;
  return {
    'x': (start.pose['x'] ?? 0) + amplitude * math.sin((2 * math.pi * t) / 400),
  };
}

const Move<double> _calmAmbient = Move(_calmAmbientFn, name: 'calmAmbient');

Pose? _calmLoopFn(double t, Start start, double amplitude, World _) {
  if (start.calm) {
    return {'x': start.pose['x'] ?? 0};
  }
  return {
    'x': (start.pose['x'] ?? 0) + amplitude * math.sin((2 * math.pi * t) / 400),
  };
}

const Move<double> _calmLoop = Move(_calmLoopFn, name: 'calmLoop');

Pose? _calmScrubFn(double t, Start start, double target, World _) {
  final from = start.pose['x'] ?? 0;
  if (start.calm) return {'x': t >= 0.5 ? target : from};
  return {'x': from + (target - from) * t};
}

const Move<double> _calmScrub = Move(_calmScrubFn, name: 'calmScrub');

MotionInputs _policyAwareMotion<N>(MotionScene<N> scene) {
  final source = scene.engine.value(0);
  final smoothed = scene.engine.smooth(
    source,
    spring: const SpringOptions(stiffness: 240, damping: 28),
  );
  final card = scene.engine.element(scene.node('card'), const {'x': 0});
  final meter = scene.engine.element(scene.node('meter'), const {'y': 0});
  meter.run(
    Move<Null>((t, _, _, _) => {'y': t}, name: 'meter'),
    null,
    time: smoothed,
  );
  return {
    'open': () {
      card.run(_calmSlide, const _CalmSlideParams(to: {'x': 120}, ms: 240));
      if (!scene.calm) {
        source.set(40);
      }
    },
    'toggleReduced': () {
      scene.engine.policy = MotionPolicy.reduced;
    },
  };
}

List<Object?> _writesOf(CollectingWriter<String> writer) => [
  for (final w in writer.writes) [w.time, w.node, w.pose],
];

List<Object?> _cutsOf(CollectingWriter<String> writer) => [
  for (final c in writer.cuts) [c.time, c.node],
];

void main() {
  group(MotionPolicy, () {
    group('isReduced', () {
      test('returns false for full and true for reduced across all values', () {
        final results = {
          for (final policy in MotionPolicy.values)
            policy: switch (policy) {
              MotionPolicy.full => policy.isReduced,
              MotionPolicy.reduced => policy.isReduced,
            },
        };

        expect(
          results,
          equals({MotionPolicy.full: false, MotionPolicy.reduced: true}),
        );
      });
    });

    group('createEngine and Start.calm', () {
      late ManualClock clock;
      late CollectingWriter<String> writer;

      setUp(() {
        clock = ManualClock(0);
        writer = CollectingWriter<String>(clock);
      });

      test('defaults policy to full and passes calm false in $Start', () {
        final engine = createEngine(clock: clock, writer: writer);
        final seenCalm = <bool>[];
        final probeMove = Move<Null>((t, start, _, _) {
          seenCalm.add(start.calm);
          return t > 32 ? null : {'x': t};
        });

        expect(engine.policy, equals(MotionPolicy.full));
        expect(
          const Start(at: 0, pose: {}, speed: {}, mode: LaneMode.replace).calm,
          isFalse,
        );

        engine.element('card', const {'x': 0}).run(probeMove, null);
        clock.to(16);

        expect(seenCalm, isNotEmpty);
        expect(seenCalm.every((calm) => !calm), isTrue);
      });

      test('passes calm true in $Start when created with reduced policy', () {
        final engine = createEngine(
          clock: clock,
          writer: writer,
          policy: MotionPolicy.reduced,
        );
        final seenCalm = <bool>[];
        final probeMove = Move<Null>((t, start, _, _) {
          seenCalm.add(start.calm);
          return t > 32 ? null : {'x': t};
        });

        expect(engine.policy, equals(MotionPolicy.reduced));

        engine.element('card', const {'x': 0}).run(probeMove, null);
        clock.to(16);

        expect(seenCalm, isNotEmpty);
        expect(seenCalm.every((calm) => calm), isTrue);
      });

      test(
        'ends cleanly without throwing when a calm move returns null at t = 0',
        () {
          final engine = createEngine(
            clock: clock,
            writer: writer,
            policy: MotionPolicy.reduced,
          );
          final el = engine.element('badge', const {'x': 10});

          expect(() => el.run(_calmAmbient, 20.0), returnsNormally);
          clock.to(16);

          expect(writer.poseAt('badge', 16), equals(const {'x': 10}));
          expect(writer.cuts, isEmpty);
          expect(clock.pending(), isFalse);
        },
      );
    });

    group('live policy switching', () {
      late ManualClock clock;
      late CollectingWriter<String> writer;
      late Engine<String> engine;

      setUp(() {
        clock = ManualClock(0);
        writer = CollectingWriter<String>(clock);
        engine = createEngine(clock: clock, writer: writer);
      });

      test('snaps active spatial runs with a cut on full to reduced and resumes loops on reduced to full', () {
        final card = engine.element('card', const {'x': 0});
        final spinner = engine.element('spinner', const {'x': 0});
        card.run(_calmSlide, const _CalmSlideParams(to: {'x': 100}, ms: 200));
        spinner.run(_calmLoop, 25.0);

        clock.to(50);
        expect(writer.poseAt('card', 50)?['x'], closeTo(25, 1e-6));
        expect(
          writer.poseAt('spinner', 50)?['x'],
          closeTo(25 * math.sin(math.pi / 4), 1e-6),
        );
        expect(writer.cuts, isEmpty);

        engine.policy = MotionPolicy.reduced;
        clock.to(66);
        final heldSpinnerX = writer.poseAt('spinner', 66)!['x']!;

        expect(writer.poseAt('card', 66), equals(const {'x': 100}));
        expect(
          _cutsOf(writer),
          equals([
            [66.0, 'card'],
          ]),
        );

        clock.to(116);
        expect(
          writer.poseAt('spinner', 116)?['x'],
          closeTo(heldSpinnerX, 1e-9),
        );

        engine.policy = MotionPolicy.full;
        clock.to(216);
        expect(
          (writer.poseAt('spinner', 216)!['x']! - heldSpinnerX).abs(),
          greaterThan(5),
        );
      });

      test('stops ambient null-on-calm runs where they are when switched to reduced', () {
        final dot = engine.element('dot', const {'x': 0});
        dot.run(_calmAmbient, 30.0);

        clock.to(100);
        final atSwitch = writer.poseAt('dot', 100)!['x']!;
        expect(atSwitch, closeTo(30, 1e-6));

        engine.policy = MotionPolicy.reduced;
        clock.to(116);
        clock.to(200);

        expect(writer.poseAt('dot', 200)?['x'], closeTo(atSwitch, 1e-6));
        expect(writer.cuts, isEmpty);
        expect(clock.pending(), isFalse);
      });

      test('updates future scheduled runs, paused runs, and value-driven runs without losing start pose', () {
        final futureEl = engine.element('future', const {'x': 0});
        futureEl.run(
          _calmSlide,
          const _CalmSlideParams(to: {'x': 80}, ms: 200),
          at: 100,
        );

        final pausable = engine.pausableTime();
        final pausedEl = engine.element('paused', const {'x': 0});
        pausedEl.run(
          _calmSlide,
          const _CalmSlideParams(to: {'x': 90}, ms: 200),
          time: pausable,
        );

        final progress = engine.value(0);
        final scrubbedEl = engine.element('scrubbed', const {'x': 10});
        scrubbedEl.run(_calmScrub, 110.0, time: progress);

        clock.to(40);
        pausable.pause();
        progress.set(0.25);
        clock.to(56);
        expect(writer.poseAt('scrubbed', 56)?['x'], closeTo(35, 1e-6));

        engine.policy = MotionPolicy.reduced;
        clock.to(72);

        // Scrubbed run updated Start.calm in place while keeping its original start pose of 10.
        expect(writer.poseAt('scrubbed', 72)?['x'], closeTo(10, 1e-6));
        progress.set(0.6);
        clock.to(88);
        expect(writer.poseAt('scrubbed', 88)?['x'], closeTo(110, 1e-6));

        // Future run at 100 learns calm: true and snaps with a cut when 100 arrives.
        clock.to(104);
        expect(writer.poseAt('future', 104), equals(const {'x': 80}));
        expect(
          writer.cuts.any((c) => c.node == 'future' && c.time == 104),
          isTrue,
        );

        // Resuming the paused run uses the reduced policy learned while paused.
        pausable.resume();
        clock.to(120);
        expect(writer.poseAt('paused', 120), equals(const {'x': 90}));

        // Flipping back to full restores proportional scrubbing from the original start pose 10.
        engine.policy = MotionPolicy.full;
        progress.set(0.5);
        clock.to(136);
        expect(writer.poseAt('scrubbed', 136)?['x'], closeTo(60, 1e-6));
      });

      test(
        'handles redundant policy sets and policy sets after dispose cleanly',
        () {
          final calls = <Call<String>>[];
          engine.onCall(calls.add);
          final card = engine.element('card', const {'x': 0});
          card.run(_calmSlide, const _CalmSlideParams(to: {'x': 100}, ms: 200));

          clock.to(50);
          engine.policy = MotionPolicy.full;
          clock.to(100);

          expect(calls.whereType<PolicyCall<String>>(), hasLength(1));
          expect(writer.poseAt('card', 100)?['x'], closeTo(50, 1e-6));

          engine.dispose();
          final writesBefore = writer.writes.length;
          engine.policy = MotionPolicy.reduced;

          expect(engine.policy, equals(MotionPolicy.reduced));
          expect(writer.writes, hasLength(writesBefore));
        },
      );
    });

    group('auto-cut under reduced motion', () {
      late ManualClock clock;
      late CollectingWriter<String> writer;
      late Engine<String> engine;

      setUp(() {
        clock = ManualClock(0);
        writer = CollectingWriter<String>(clock);
        engine = createEngine(
          clock: clock,
          writer: writer,
          policy: MotionPolicy.reduced,
        );
      });

      test(
        'cuts element and derived followers when a calm move snaps at t = 0',
        () {
          final lead = engine.element('lead', const {'x': 0});
          engine.derive('shadow', [
            lead,
          ], (poses) => {'x': (poses[0]['x'] ?? 0) * 2});
          clock.to(16);
          expect(writer.cuts, isEmpty);

          lead.run(_calmSlide, const _CalmSlideParams(to: {'x': 50}, ms: 200));
          clock.to(32);

          expect(writer.poseAt('lead', 32), equals(const {'x': 50}));
          expect(writer.poseAt('shadow', 32), equals(const {'x': 100}));
          expect(
            _cutsOf(writer),
            equals([
              [32.0, 'lead'],
              [32.0, 'shadow'],
            ]),
          );
        },
      );

      test('does not cut when a move starts at start.pose or snaps to the current pose', () {
        final smooth = engine.element('smooth', const {'x': 0});
        final settled = engine.element('settled', const {'x': 50});
        clock.to(16);

        smooth.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 200));
        settled.run(_calmSlide, const _CalmSlideParams(to: {'x': 50}, ms: 200));
        clock.to(32);

        expect(writer.cuts, isEmpty);
      });
    });

    group('$PolicyCall and replay', () {
      test(
        'records $PolicyCall and replays writes and cuts deterministically',
        () {
          final clock = ManualClock(0);
          final writer = CollectingWriter<String>(clock);
          final engine = createEngine(clock: clock, writer: writer);
          final rec = record(engine);

          final card = engine.element('card', const {'x': 0});
          final loopEl = engine.element('loop', const {'x': 0});
          card.run(_calmSlide, const _CalmSlideParams(to: {'x': 120}, ms: 300));
          loopEl.run(_calmLoop, 20.0);

          final times = <double>[];
          for (double t = 16; t <= 240; t += 16) {
            times.add(t);
            clock.to(t);
            if (t == 64) {
              clock.set(70);
              engine.policy = MotionPolicy.reduced;
            }
            if (t == 144) {
              engine.policy = MotionPolicy.full;
            }
          }
          rec.stop();

          final policyCalls = rec.calls
              .whereType<PolicyCall<String>>()
              .toList();
          expect(
            [for (final c in policyCalls) (c.time, c.policy)],
            equals([(70.0, MotionPolicy.reduced), (144.0, MotionPolicy.full)]),
          );

          final replayClock = ManualClock(0);
          final replayWriter = CollectingWriter<String>(replayClock);
          replay(
            rec.calls,
            clock: replayClock,
            writer: replayWriter,
            times: times,
          );

          expect(_writesOf(replayWriter), equals(_writesOf(writer)));
          expect(_cutsOf(replayWriter), equals(_cutsOf(writer)));
        },
      );
    });

    test('replays an engine that was reduced before the recording', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine(
        clock: clock,
        writer: writer,
        policy: MotionPolicy.reduced,
      );
      final rec = record(engine);
      engine
          .element('card', const {'x': 0})
          .run(_calmSlide, const _CalmSlideParams(to: {'x': 120}, ms: 300));
      final times = [for (double t = 16; t <= 400; t += 16) t];
      times.forEach(clock.to);

      final replayClock = ManualClock(0);
      final replayWriter = CollectingWriter<String>(replayClock);
      replay(rec.calls, clock: replayClock, writer: replayWriter, times: times);

      expect(_writesOf(replayWriter), equals(_writesOf(writer)));
      expect(_cutsOf(replayWriter), equals(_cutsOf(writer)));
    });

    group('Engine.smooth with $SpringOptions', () {
      late ManualClock clock;
      late CollectingWriter<String> writer;
      late Engine<String> engine;

      setUp(() {
        clock = ManualClock(0);
        writer = CollectingWriter<String>(clock);
        engine = createEngine(clock: clock, writer: writer);
      });

      test('matches explicit stiffness and damping and allows individual overrides', () {
        const springOption = SpringOptions(stiffness: 320, damping: 28);
        final sourceA = engine.value(0);
        final sourceB = engine.value(0);
        final sourceC = engine.value(0);
        final sourceD = engine.value(0);

        final bySpring = engine.smooth(sourceA, spring: springOption);
        final byExplicit = engine.smooth(
          sourceB,
          stiffness: springOption.stiffness,
          damping: springOption.damping,
        );
        final overridden = engine.smooth(
          sourceC,
          stiffness: 400,
          spring: springOption,
        );
        final overriddenExplicit = engine.smooth(
          sourceD,
          stiffness: 400,
          damping: springOption.damping,
        );

        sourceA.set(100);
        sourceB.set(100);
        sourceC.set(100);
        sourceD.set(100);

        for (final t in [16.0, 48.0, 120.0, 240.0]) {
          clock.to(t);
          expect(bySpring.current, equals(byExplicit.current));
          expect(bySpring.speed, equals(byExplicit.speed));
          expect(overridden.current, equals(overriddenExplicit.current));
          expect(overridden.speed, equals(overriddenExplicit.speed));
        }
      });

      test(
        'throws $RangeError before emitting calls when $SpringOptions has zero damping',
        () {
          final source = engine.value(0);
          final calls = <Call<String>>[];
          engine.onCall(calls.add);

          expect(
            () => engine.smooth(
              source,
              spring: const SpringOptions(stiffness: 200, damping: 0),
            ),
            throwsRangeError,
          );
          expect(calls, isEmpty);
        },
      );
    });

    group('$MotionScene.calm and checkMotion', () {
      test(
        'exposes calm on $MotionScene and checks calm-snapping motions cleanly',
        () {
          final clock = ManualClock(0);
          final writer = CollectingWriter<String>(clock);
          final engine = createEngine(clock: clock, writer: writer);
          final scene = motionScene<String>(engine, (name, _) => name);

          expect(scene.calm, isFalse);
          engine.policy = MotionPolicy.reduced;
          expect(scene.calm, isTrue);

          final script = parseMotionScript(
            jsonEncode({
              'bursts': [
                [
                  {'call': 'open', 'after': 50},
                  {'probe': 'opened', 'after': 50},
                ],
              ],
            }),
          );

          final fullReport = checkMotion(_policyAwareMotion, script);
          final reducedReport = checkMotion(
            _policyAwareMotion,
            script,
            policy: MotionPolicy.reduced,
          );

          expect(fullReport.clean, isTrue, reason: '$fullReport');
          expect(fullReport.probes['opened']!['card']!['x'], lessThan(120));
          expect(fullReport.probes['opened']!['meter']!['y'], greaterThan(0));

          expect(reducedReport.clean, isTrue, reason: '$reducedReport');
          expect(
            reducedReport.probes['opened']!['card'],
            equals(const {'x': 120}),
          );
          expect(
            reducedReport.probes['opened']!['meter'],
            equals(const {'y': 0}),
          );

          final toggleScript = parseMotionScript(
            jsonEncode({
              'bursts': [
                [
                  {'call': 'open'},
                  {'call': 'toggleReduced', 'after': 40},
                  {'probe': 'afterToggle', 'after': 30},
                ],
              ],
            }),
          );
          final toggleReport = checkMotion(_policyAwareMotion, toggleScript);
          expect(toggleReport.clean, isTrue, reason: '$toggleReport');
          expect(
            toggleReport.probes['afterToggle']!['card'],
            equals(const {'x': 120}),
          );
        },
      );
    });
  });
}
