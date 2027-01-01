import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

void main() {
  group('easeTo with distance', () {
    test('whole way takes ms', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine<String>(clock: clock, writer: writer);
      final box = engine.element('box', const {'x': 0});

      final run = box.easeTo(
        const {'x': 100},
        ms: 1000,
        ease: Eases.linear,
        distance: const {'x': 100},
      );
      expect(run.lands, closeTo(1000, 1e-6));

      clock.step(500);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(50, 1e-6));

      clock.step(500);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(100, 1e-6));
    });

    test('turned back at half takes half', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine<String>(clock: clock, writer: writer);
      final box = engine.element('box', const {'x': 0});

      box.easeTo(
        const {'x': 100},
        ms: 1000,
        ease: Eases.linear,
        distance: const {'x': 100},
      );
      clock.step(500);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(50, 1e-6));

      final back = box.easeTo(
        const {'x': 0},
        ms: 1000,
        ease: Eases.linear,
        distance: const {'x': 100},
      );
      expect(back.lands, closeTo(1000, 1e-6));

      clock.step(250);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(25, 1e-6));

      clock.step(250);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(0, 1e-6));
    });

    test('without distance or with unmatched keys is unchanged', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine<String>(clock: clock, writer: writer);
      final a = engine.element('a', const {'x': 50});
      final b = engine.element('b', const {'x': 50});

      final runA = a.easeTo(const {'x': 100}, ms: 1000, ease: Eases.linear);
      final runB = b.easeTo(
        const {'x': 100},
        ms: 1000,
        ease: Eases.linear,
        distance: const {'y': 100},
      );
      expect(runA.lands, closeTo(1000, 1e-6));
      expect(runB.lands, closeTo(1000, 1e-6));

      clock.step(500);
      expect(writer.poseAt('a', clock.now())?['x'], closeTo(75, 1e-6));
      expect(writer.poseAt('b', clock.now())?['x'], closeTo(75, 1e-6));
    });

    test('longest share wins with two keys', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine<String>(clock: clock, writer: writer);
      final box = engine.element('box', const {'x': 0, 'y': 0});

      // x: 25/100 = 0.25, y: 75/100 = 0.75 -> 750 ms for both.
      final run = box.easeTo(
        const {'x': 25, 'y': 75},
        ms: 1000,
        ease: Eases.linear,
        distance: const {'x': 100, 'y': 100},
      );
      expect(run.lands, closeTo(750, 1e-6));

      clock.step(375);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(12.5, 1e-6));
      expect(writer.poseAt('box', clock.now())?['y'], closeTo(37.5, 1e-6));

      clock.step(375);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(25, 1e-6));
      expect(writer.poseAt('box', clock.now())?['y'], closeTo(75, 1e-6));
    });

    test('with wrap the short way counts', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine<String>(clock: clock, writer: writer);
      final dial = engine.element('dial', const {'rotate': 350});

      // Shortest way from 350 to 10 mod 360 is +20 -> 20/180 of 900 ms = 100 ms.
      final run = dial.easeTo(
        const {'rotate': 10},
        ms: 900,
        ease: Eases.linear,
        wrap: const {'rotate': 360},
        distance: const {'rotate': 180},
      );
      expect(run.lands, closeTo(100, 1e-6));

      clock.step(50);
      expect(writer.poseAt('dial', clock.now())?['rotate'], closeTo(360, 1e-6));

      clock.step(50);
      expect(writer.poseAt('dial', clock.now())?['rotate'], closeTo(370, 1e-6));
    });

    test('already there ends in 1 ms without throwing or NaN', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine<String>(clock: clock, writer: writer);
      final box = engine.element('box', const {'x': 100});

      final run = box.easeTo(
        const {'x': 100},
        ms: 1000,
        ease: Eases.linear,
        distance: const {'x': 100},
      );
      expect(run.lands, closeTo(1, 1e-6));

      clock.step(1);
      final x = writer.poseAt('box', clock.now())?['x'];
      expect(x, isNotNull);
      expect(x!.isNaN, isFalse);
      expect(x, closeTo(100, 1e-6));

      clock.step(2);
      expect(clock.pending(), isFalse);
    });

    test('bad distance values throw RangeError', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine<String>(clock: clock, writer: writer);
      final box = engine.element('box', const {'x': 0});

      for (final bad in [
        0.0,
        -10.0,
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => box.run(
            easeTo,
            EaseToParams(to: const {'x': 100}, ms: 1000, distance: {'x': bad}),
          ),
          throwsRangeError,
        );
      }
    });

    test('carrySpeed(easeTo) lands at the shorter time', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine<String>(clock: clock, writer: writer);
      final box = engine.element('box', const {'x': 0});

      box.run(
        easeTo,
        const EaseToParams(to: {'x': 100}, ms: 1000, ease: Eases.linear),
      );
      clock.step(500);

      final back = box.run(
        carrySpeed(easeTo),
        const EaseToParams(
          to: {'x': 0},
          ms: 1000,
          ease: Eases.linear,
          distance: {'x': 100},
        ),
      );
      expect(back.lands, closeTo(1000, 1e-6));

      clock.step(500);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(0, 1e-6));
    });
  });
}
