import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart' hide follow;
import 'package:gerak/src/core/value.dart'
    show SetValueState, SmoothValueState, motionStateAt;
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

String describeMotionState(ValueMotionState state) => switch (state) {
  ManualValue() => 'manual',
  FlingValue(:final at, :final to, :final lands) => 'fling($at,$to,$lands)',
  SmoothValue(:final to, :final lands) => 'smooth($to,$lands)',
};

void main() {
  group('Value.flingTo and ValueMotionState', () {
    test('snaps to nearest point from projected landing and updates ValueMotionState', () {
      final b = bench();
      final v = b.engine.value(0);
      expect(describeMotionState(v.motionState), equals('manual'));

      // Drag from 0 to 40 over 40 ms -> speed = 1000 u/s.
      v.set(0);
      b.clock.to(40);
      v.set(40);
      expect(v.speed, closeTo(1000, 1e-3));

      const points = [0.0, 200.0, 500.0, 800.0];
      final projected = projectedEnd(from: 40, speed: 1000);
      final expectedTarget = nearestPoint(projected, points);

      v.flingTo(points: points);
      final active = v.motionState;
      expect(active, isA<FlingValue>());
      final fling = active as FlingValue;
      expect(fling.at, equals(40));
      expect(fling.to, equals(expectedTarget));
      expect(fling.lands, greaterThan(40));

      b.clock.to(fling.lands + 10);
      expect(v.current, closeTo(expectedTarget, 1e-6));
      expect(v.speed, equals(0));
      expect(v.motionState, isA<ManualValue>());
    });

    test('supports custom snap rule and mid-fling retargeting with velocity continuity', () {
      final b = bench();
      final v = b.engine.value(0);
      v.flingTo(
        speed: 800,
        snap: (projected) => (projected / 100).round() * 100.0,
      );
      final firstState = v.motionState as FlingValue;
      expect(firstState.to, greaterThan(0));

      // Advance mid-fling; value has live non-zero velocity.
      b.clock.to(80);
      final midPos = v.current;
      final midSpeed = v.speed;
      expect(midSpeed, isNot(0));

      // Retarget mid-fling inheriting current fling velocity.
      v.flingTo(points: const [0, 1000]);
      final secondState = v.motionState as FlingValue;
      expect(secondState.at, equals(80));
      expect(v.current, closeTo(midPos, 1e-6));
      expect(v.speed, closeTo(midSpeed, 1e-6));

      b.clock.to(secondState.lands + 10);
      expect(v.current, closeTo(secondState.to, 1e-6));
    });

    test(
      'supports free exponential decay when neither points nor snap is given',
      () {
        final b = bench();
        final v = b.engine.value(10);
        v.flingTo(speed: 600, rate: decayRateFast, restSpeed: 1.0);

        final duration = decayDuration(
          600,
          rate: decayRateFast,
          restSpeed: 1.0,
        );
        final expectedEnd = decayPosition(
          from: 10,
          speed: 600,
          ms: duration,
          rate: decayRateFast,
        );
        final state = v.motionState as FlingValue;
        expect(state.lands, closeTo(duration, 1e-6));
        expect(state.to, closeTo(expectedEnd, 1e-6));

        b.clock.to(duration / 2);
        expect(
          v.current,
          closeTo(
            decayPosition(
              from: 10,
              speed: 600,
              ms: duration / 2,
              rate: decayRateFast,
            ),
            1e-6,
          ),
        );
        expect(
          v.speed,
          closeTo(
            decaySpeed(speed: 600, ms: duration / 2, rate: decayRateFast),
            1e-6,
          ),
        );

        b.clock.to(duration + 16);
        expect(v.current, closeTo(expectedEnd, 1e-6));
        expect(v.speed, equals(0));
        expect(v.motionState, isA<ManualValue>());
      },
    );

    test('interrupts active fling seamlessly on set()', () {
      final b = bench();
      final v = b.engine.value(0);
      v.flingTo(points: const [0, 500], speed: 1200);
      expect(v.motionState, isA<FlingValue>());

      b.clock.to(50);
      v.set(123);
      expect(v.motionState, isA<ManualValue>());
      expect(v.current, equals(123));

      b.clock.to(500);
      expect(v.current, equals(123));
    });

    test(
      'fires watch and cross during fling without double-firing on set()',
      () {
        final b = bench();
        final v = b.engine.value(0);
        final watched = <double>[];
        final crossed = <String>[];
        b.engine.watch(v, watched.add);
        b.engine.cross(v, 50, (d) => crossed.add('50:${d.name}'));
        b.engine.cross(v, 150, (d) => crossed.add('150:${d.name}'));

        b.clock.to(16);
        expect(watched, equals([0]));

        v.flingTo(points: const [0, 200], speed: 1000);
        // Advance until v has crossed 50 but not yet 150.
        var t = 16.0;
        while (v.current < 60 && t < 500) {
          t += 16;
          b.clock.to(t);
        }
        expect(crossed, equals(['50:forward']));
        expect(watched.length, greaterThan(2));

        // Interrupt with set(180): must fire 150:forward, must NOT re-fire 50:forward.
        v.set(180);
        expect(crossed, equals(['50:forward', '150:forward']));

        // Advance further: no extra fling crossings.
        b.clock.to(t + 200);
        expect(crossed, equals(['50:forward', '150:forward']));
      },
    );

    test('smoothed follower converges to fling target and exposes SmoothValue via motionStateAt', () {
      final b = bench();
      final v = b.engine.value(0);
      final s = b.engine.smooth(v);
      final el = b.engine.element(Node('dot'), {'x': 0});
      el.run(follow, 1000.0, time: s);

      v.flingTo(points: const [0, 300], speed: 1200);
      for (var t = 16.0; t <= 3000; t += 16) {
        b.clock.to(t);
      }
      expect(v.current, closeTo(300, 1e-6));
      expect(s.current, closeTo(300, 1e-6));
      expect(b.writer.poseAt(el.node, 3000)?['x'], closeTo(300, 1e-3));

      // Direct verification of SmoothValue variant in ValueMotionState.
      final rawSource = SetValueState(10, 0);
      final rawSmooth = SmoothValueState(
        11,
        rawSource,
        0,
        const SpringOptions(),
      );
      final smoothState = motionStateAt(rawSmooth, 0);
      expect(smoothState, isA<SmoothValue>());
      expect(describeMotionState(smoothState), startsWith('smooth('));
    });

    test('honours MotionPolicy.reduced: snaps with cut for snapped fling, rests in place for free decay', () {
      final b = bench();
      b.engine.policy = MotionPolicy.reduced;
      final v = b.engine.value(0);
      final node = Node('sheet');
      final el = b.engine.element(node, {'x': 0});
      el.run(follow, 1000.0, time: v);
      b.clock.to(16);
      final cutsBefore = b.writer.cuts.length;

      // Snapped fling under reduced motion -> jumps to target and marks cut.
      v.flingTo(points: const [0, 300], speed: 1200);
      b.clock.to(32);
      expect(v.current, equals(300));
      expect(v.motionState, isA<ManualValue>());
      expect(b.writer.cuts.length, greaterThan(cutsBefore));

      // Free decay under reduced motion -> stays at current value, no coast, no cut.
      final cutsAfterSnap = b.writer.cuts.length;
      v.flingTo(speed: 1000);
      b.clock.to(48);
      expect(v.current, equals(300));
      expect(v.motionState, isA<ManualValue>());
      expect(b.writer.cuts.length, equals(cutsAfterSnap));
    });

    test('replays FlingCall deterministically', () {
      final b = bench();
      final rec = record(b.engine);
      final node = Node('card');
      final v = b.engine.value(0);
      b.engine.element(node, {'x': 0}).run(follow, 1000.0, time: v);

      final times = frames(60, 1000);
      drive(b.clock, times, {
        16: () => v.set(20),
        32: () => v.set(45),
        48: () => v.flingTo(points: const [0, 200, 400]),
        200: () => v.flingTo(speed: -300, rate: decayRateFast),
      });
      rec.stop();

      final rClock = ManualClock(0);
      final rWriter = CollectingWriter<Node>(rClock);
      replay(rec.calls, clock: rClock, writer: rWriter, times: times);

      expect(
        track(rWriter, node, 'x', times, const {'x': 0}),
        equals(track(b.writer, node, 'x', times, const {'x': 0})),
      );
    });

    test('validates flingTo parameters', () {
      final b = bench();
      final v = b.engine.value(0);

      expect(
        () => v.flingTo(points: const [0, 100], snap: (p) => p),
        throwsArgumentError,
      );
      expect(() => v.flingTo(rate: 0), throwsRangeError);
      expect(() => v.flingTo(rate: 1), throwsRangeError);
      expect(() => v.flingTo(rate: double.nan), throwsRangeError);
      expect(() => v.flingTo(restSpeed: 0), throwsRangeError);
      expect(() => v.flingTo(speed: double.infinity), throwsRangeError);
      expect(
        () =>
            v.flingTo(spring: const SpringOptions(stiffness: 100, damping: 0)),
        throwsRangeError,
      );
      expect(() => v.flingTo(points: const []), throwsArgumentError);
      expect(() => v.flingTo(snap: (_) => double.nan), throwsRangeError);
    });
  });

  group('a smoothed value after a flung one', () {
    for (final points in [
      null,
      const [0.0, 600.0],
    ]) {
      final kind = points == null ? 'coasting' : 'snapping';

      test('trails a $kind fling as it trails a value set every ms', () {
        final b = bench();
        final flung = b.engine.value(0);
        final byHand = b.engine.value(0);
        final smoothed = b.engine.smooth(flung);
        final expected = b.engine.smooth(byHand);

        flung.flingTo(speed: 2000, points: points);
        for (var t = 1.0; t <= 6000; t += 1) {
          b.clock.to(t);
          byHand.set(flung.current);
          expect(smoothed.current, closeTo(expected.current, 2), reason: '$t');
        }
        expect(smoothed.current, closeTo(flung.current, 0.01));
      });
    }

    test('keeps its place and speed when a set interrupts the fling', () {
      final b = bench();
      final value = b.engine.value(0);
      final smoothed = b.engine.smooth(value);
      value.flingTo(speed: 2000);
      b.clock.to(200);
      final place = smoothed.current;
      final speed = smoothed.speed;

      value.set(0);

      expect(smoothed.current, closeTo(place, 1e-9));
      expect(smoothed.speed, closeTo(speed, 1e-9));
      b.clock.to(3000);
      expect(smoothed.current, closeTo(0, 1e-6));
    });

    test('follows a fling that was already under way when it was made', () {
      final b = bench();
      final value = b.engine.value(0)..flingTo(speed: 2000);
      b.clock.to(100);
      final smoothed = b.engine.smooth(value);
      expect(smoothed.current, closeTo(value.current, 1e-9));

      b.clock.to(6000);
      expect(smoothed.current, closeTo(value.current, 1e-6));
    });
  });
}
