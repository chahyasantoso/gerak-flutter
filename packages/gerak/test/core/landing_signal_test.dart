import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

void main() {
  group('Run.lands and Run.settles', () {
    test(
      'reports landing and settling times for springTo, kick, and shift',
      () {
        final b = bench();
        final el = b.engine.element(Node('box'), {'x': 0, 'y': 0});
        const opt = SpringOptions(stiffness: 200, damping: 24);

        final rSpring = el.run(
          springTo,
          const SpringToParams(to: {'x': 100}, spring: opt),
        );
        final expectedSpringEnd = springLanding(-100, 0, opt);
        expect(rSpring.lands, closeTo(expectedSpringEnd, 1e-6));
        expect(
          rSpring.settles,
          closeTo(math.min(expectedSpringEnd, opt.settlesIn), 1e-6),
        );

        // Already at target with zero speed -> 0 duration.
        final rZero = el.run(
          springTo,
          const SpringToParams(to: {'y': 0}, spring: opt),
        );
        expect(rZero.lands, equals(0));
        expect(rZero.settles, equals(0));

        b.clock.to(100);
        final el2 = b.engine.element(Node('kicked'), {'x': 0});
        final rKick = el2.run(
          kick,
          const KickParams(speed: {'x': 500}, spring: opt),
        );
        final expectedKickEnd = springLanding(0, 500, opt);
        expect(rKick.lands, closeTo(100 + expectedKickEnd, 1e-6));
        expect(
          rKick.settles,
          closeTo(100 + math.min(expectedKickEnd, opt.settlesIn), 1e-6),
        );

        final el3 = b.engine.element(Node('shifted'), {'x': 0});
        final rShift = el3.run(shift, const ShiftParams(x: 40, spring: opt));
        final expectedShiftEnd = springLanding(40, 0, opt);
        expect(rShift.lands, closeTo(100 + expectedShiftEnd, 1e-6));
        expect(
          rShift.settles,
          closeTo(100 + math.min(expectedShiftEnd, opt.settlesIn), 1e-6),
        );
      },
    );

    test('reports timing for easeTo, arc, and throwOut', () {
      final b = bench();
      b.clock.to(50);
      final el = b.engine.element(Node('card'), {'x': 0, 'y': 0});

      final rEase = el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 300));
      expect(rEase.lands, equals(350));
      expect(rEase.settles, equals(350));

      final rArc = el.run(
        arc,
        const ArcParams(to: {'x': 100}, ms: 250, height: 40),
      );
      expect(rArc.lands, equals(300));
      expect(rArc.settles, equals(300));

      final rThrow = el.run(
        throwOut,
        const ThrowOutParams(vx: 100, vy: -200, ms: 400),
      );
      expect(rThrow.lands, equals(450));
      expect(rThrow.settles, equals(450));
    });

    test('reports timing for decay and snapTo', () {
      final b = bench();
      b.clock.to(20);
      final el = b.engine.element(Node('dial'), {'x': 0, 'y': 0});

      final rDecay = el.run(
        decay,
        const DecayParams(keys: ['x', 'y'], speed: {'x': 300, 'y': 600}),
      );
      final expectedDecay = decayDuration(600);
      expect(rDecay.lands, closeTo(20 + expectedDecay, 1e-6));
      expect(rDecay.settles, closeTo(20 + expectedDecay, 1e-6));

      const opt = SpringOptions(stiffness: 180, damping: 24);
      final rSnap = el.run(
        snapTo,
        SnapToParams(
          key: 'x',
          points: const [0, 100, 200],
          speed: 300,
          spring: opt,
        ),
      );
      final projected = projectedEnd(from: 0, speed: 300);
      final goal = nearestPoint(projected, const [0, 100, 200]);
      final expectedSnapEnd = springLanding(0 - goal, 300, opt);
      expect(rSnap.lands, closeTo(20 + expectedSnapEnd, 1e-6));
      expect(
        rSnap.settles,
        closeTo(20 + math.min(expectedSnapEnd, opt.settlesIn), 1e-6),
      );
    });

    test('aligns timing to the grid for stepped moves', () {
      final b = bench();
      b.clock.to(25);
      final el = b.engine.element(Node('sprite'), {'x': 0});
      final steppedEase = stepped(easeTo, fps: 10); // 100 ms grid
      final run = el.run(
        steppedEase,
        const EaseToParams(to: {'x': 50}, ms: 210),
      );
      // 25 + 210 = 235 -> ceiling to 100 ms grid = 300.
      expect(run.lands, closeTo(300, 1e-6));
      expect(run.settles, closeTo(300, 1e-6));

      // Wrapping a move without timing returns null.
      final steppedCustom = stepped(glide, fps: 12);
      final customRun = el.run(steppedCustom, const GlideParams({'x': 10}));
      expect(customRun.lands, isNull);
      expect(customRun.settles, isNull);
    });

    test('recomputes timing on change and clears on stop, waiting, custom, value, pausable, or removal', () {
      final b = bench();
      final el = b.engine.element(Node('box'), {'x': 0});

      // Waiting future run -> null until startAt.
      final futureRun = el.run(
        easeTo,
        const EaseToParams(to: {'x': 100}, ms: 200),
        at: 100,
      );
      expect(futureRun.lands, isNull);
      expect(futureRun.settles, isNull);

      b.clock.to(100);
      expect(futureRun.lands, equals(300));
      expect(futureRun.settles, equals(300));

      // Recomputed after change.
      b.clock.to(150);
      futureRun.change(const EaseToParams(to: {'x': 200}, ms: 400));
      expect(futureRun.lands, equals(550));
      expect(futureRun.settles, equals(550));

      // Cleared after stop.
      futureRun.stop();
      expect(futureRun.lands, isNull);
      expect(futureRun.settles, isNull);

      // Custom move without timing -> null.
      final custom = el.run(glide, const GlideParams({'x': 50}));
      expect(custom.lands, isNull);
      expect(custom.settles, isNull);

      // Value-driven run -> null.
      final v = b.engine.value(0);
      final vRun = el.run(
        easeTo,
        const EaseToParams(to: {'x': 100}, ms: 200),
        time: v,
      );
      expect(vRun.lands, isNull);
      expect(vRun.settles, isNull);

      // PausableTime-driven run -> null.
      final pt = b.engine.pausableTime();
      final pRun = el.run(
        easeTo,
        const EaseToParams(to: {'x': 100}, ms: 200),
        time: pt,
      );
      expect(pRun.lands, isNull);
      expect(pRun.settles, isNull);

      // Removed element -> null.
      final liveRun = el.run(
        easeTo,
        const EaseToParams(to: {'x': 100}, ms: 200),
      );
      expect(liveRun.lands, equals(350));
      el.remove();
      expect(liveRun.lands, isNull);
      expect(liveRun.settles, isNull);
    });

    test('updates timing when MotionPolicy.reduced is toggled live', () {
      final b = bench();
      final el = b.engine.element(Node('card'), {'x': 0, 'y': 0});
      final rSpring = el.run(springTo, const SpringToParams(to: {'x': 100}));
      final rArc = el.run(
        arc,
        const ArcParams(to: {'y': 100}, ms: 400, height: 30),
        lane: 'arc',
      );
      expect(rSpring.lands, greaterThan(100));
      expect(rArc.lands, equals(400));

      b.clock.to(80);
      b.engine.policy = MotionPolicy.reduced;
      expect(rSpring.lands, equals(80));
      expect(rSpring.settles, equals(80));
      expect(rArc.lands, equals(80));
      expect(rArc.settles, equals(80));

      // New runs under reduced policy also report 0 relative duration for calm-snapping moves.
      final rDecay = el.run(
        decay,
        const DecayParams(keys: ['x'], speed: {'x': 500}),
      );
      expect(rDecay.lands, equals(80));
      expect(rDecay.settles, equals(80));
    });
  });

  group('Element.signal(key)', () {
    test(
      'reads composed current and speed and caches the signal instance per key',
      () {
        final b = bench();
        final el = b.engine.element(Node('box'), {'x': 10});
        final sigX = el.signal('x');
        expect(identical(sigX, el.signal('x')), isTrue);
        expect(sigX.current, equals(10));
        expect(sigX.speed, equals(0));
        expect(el.signal('opacity').current, equals(1));

        el.run(
          easeTo,
          const EaseToParams(to: {'x': 110}, ms: 100, ease: Eases.linear),
        );
        el.lane('bump', mode: LaneMode.add);
        el.run(hold, const <String, double>{'x': 20}, lane: 'bump');

        b.clock.to(50);
        expect(sigX.current, closeTo(80, 1e-6));
        expect(sigX.speed, closeTo(1000, 1e-3));
      },
    );

    test('watches pose changes and sleeps once the element settles', () {
      final b = bench();
      final el = b.engine.element(Node('box'), {'x': 0});
      final seen = <double>[];
      b.engine.watch(el.signal('x'), seen.add);

      b.clock.step(16);
      expect(seen, equals([0]));
      expect(b.clock.pending(), isFalse);

      el.run(
        easeTo,
        const EaseToParams(to: {'x': 100}, ms: 100, ease: Eases.linear),
      );
      for (var t = 16.0; t <= 160; t += 16) {
        b.clock.to(t);
      }
      expect(seen.last, equals(100));
      expect(seen.length, greaterThan(3));
      expect(b.clock.pending(), isFalse);
    });

    test('crosses detents forward and back and shares ordering across repeated signal(key) calls', () {
      final b = bench();
      final el = b.engine.element(Node('slider'), {'x': 0});
      final events = <String>[];

      // Register via repeated el.signal('x') calls in reverse order to verify shared _CrossGroup sorting.
      b.engine.cross(el.signal('x'), 60, (d) => events.add('60:${d.name}'));
      b.engine.cross(el.signal('x'), 30, (d) => events.add('30:${d.name}'));

      el.run(
        easeTo,
        const EaseToParams(to: {'x': 100}, ms: 100, ease: Eases.linear),
      );
      for (var t = 20.0; t <= 120; t += 20) {
        b.clock.to(t);
      }
      expect(events, equals(['30:forward', '60:forward']));

      el.run(
        easeTo,
        const EaseToParams(to: {'x': 0}, ms: 100, ease: Eases.linear),
      );
      for (var t = 140.0; t <= 240; t += 20) {
        b.clock.to(t);
      }
      expect(
        events,
        equals(['30:forward', '60:forward', '60:back', '30:back']),
      );
    });

    test('reads safely after element removal and lets watchers sleep', () {
      final b = bench();
      final el = b.engine.element(Node('ghost'), {'x': 0});
      final sig = el.signal('x');
      final seen = <double>[];
      b.engine.watch(sig, seen.add);

      el.set(const {'x': 42});
      b.clock.to(16);
      expect(sig.current, equals(42));
      expect(seen, equals([42]));

      el.remove();
      b.clock.to(32);
      expect(sig.current, equals(42));
      expect(sig.speed, equals(0));
      expect(b.clock.pending(), isFalse);
    });

    test('rejects element.signal() as run time, lane weight, or smooth source, and rejects foreign signals', () {
      final b = bench();
      final el = b.engine.element(Node('box'), {'x': 0});
      final sig = el.signal('x');

      const barred =
          "gerak: element.signal() cannot be a run's time, a lane's weight or a smooth source";
      expect(
        () => el.run(hold, const <String, double>{'x': 1}, time: sig),
        throwsA(
          isA<ArgumentError>().having((e) => e.message, 'message', barred),
        ),
      );
      expect(
        () => el.lane('fade', mode: LaneMode.add, weightBy: sig),
        throwsA(
          isA<ArgumentError>().having((e) => e.message, 'message', barred),
        ),
      );
      expect(
        () => Function.apply(b.engine.smooth, [sig]),
        throwsA(isA<TypeError>()),
      );

      final other = bench();
      final foreignSig = other.engine
          .element(Node('other'), {'x': 0})
          .signal('x');
      const foreign = 'gerak: this value was not made by this engine';
      expect(
        () => b.engine.watch(foreignSig, (_) {}),
        throwsA(
          isA<ArgumentError>().having((e) => e.message, 'message', foreign),
        ),
      );
      expect(
        () => b.engine.cross(foreignSig, 10, (_) {}),
        throwsA(
          isA<ArgumentError>().having((e) => e.message, 'message', foreign),
        ),
      );
      expect(
        () => el.run(hold, const <String, double>{'x': 1}, time: foreignSig),
        throwsA(
          isA<ArgumentError>().having((e) => e.message, 'message', foreign),
        ),
      );
    });
  });
}
