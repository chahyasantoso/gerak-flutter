import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart' hide follow;
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

void main() {
  group('Engine.value bounds (min, max, give)', () {
    test('hard-clamps values when give is omitted', () {
      final b = bench();
      final v = b.engine.value(-20, min: 0, max: 100);
      expect(v.current, equals(0));

      v.set(50);
      expect(v.current, equals(50));

      v.set(150);
      expect(v.current, equals(100));

      v.set(-10);
      expect(v.current, equals(0));
    });

    test(
      'applies rubber-band resistance beyond min and max when give is set',
      () {
        final b = bench();
        final v = b.engine.value(0, min: 0, max: 100, give: 60);

        v.set(40);
        expect(v.current, equals(40));

        v.set(-50);
        expect(
          v.current,
          closeTo(rubberBand(-50, min: 0, max: 100, give: 60), 1e-9),
        );
        expect(v.current, lessThan(0));
        expect(v.current, greaterThan(-60));

        v.set(200);
        expect(
          v.current,
          closeTo(rubberBand(200, min: 0, max: 100, give: 60), 1e-9),
        );
        expect(v.current, greaterThan(100));
        expect(v.current, lessThan(160));
      },
    );

    test('supports one-sided bounds with and without give', () {
      final b = bench();
      final lowOnly = b.engine.value(-30, min: 0);
      expect(lowOnly.current, equals(0));
      lowOnly.set(500);
      expect(lowOnly.current, equals(500));

      final highOnly = b.engine.value(200, max: 100, give: 50);
      expect(
        highOnly.current,
        closeTo(rubberBand(200, min: 100, max: 100, give: 50), 1e-9),
      );
      highOnly.set(-999);
      expect(highOnly.current, equals(-999));
    });

    test('flingTo after overscroll springs back cleanly to the boundary', () {
      final b = bench();
      final v = b.engine.value(0, min: 0, max: 100, give: 60);

      // Pull past lower edge and release with zero speed.
      v.set(-80);
      final overscrolled = v.current;
      expect(overscrolled, lessThan(0));

      v.flingTo();
      final state = v.motionState as FlingValue;
      expect(state.to, equals(0));
      expect(state.lands, greaterThan(0));

      b.clock.to(state.lands + 16);
      expect(v.current, closeTo(0, 1e-6));
      expect(v.motionState, isA<ManualValue>());

      // Fling fast from inside bounds past upper bound -> returns to max (100).
      v.set(80);
      v.flingTo(speed: 1000);
      final hiState = v.motionState as FlingValue;
      expect(hiState.to, equals(100));
      b.clock.to(hiState.lands + 16);
      expect(v.current, closeTo(100, 1e-6));
    });

    test('replays bounded rubber-band values identically without double-applying bounds', () {
      final b = bench();
      final rec = record(b.engine);
      final node = Node('scroll');
      final v = b.engine.value(-20, min: 0, max: 100, give: 60);
      b.engine.element(node, {'x': 0}).run(follow, 1000.0, time: v);

      final times = frames(60, 800);
      drive(b.clock, times, {
        16: () => v.set(-50),
        32: () => v.set(-90),
        48: () => v.flingTo(),
        400: () => v.set(160),
        432: () => v.flingTo(),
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

    test('validates bounds parameters and finite values', () {
      final b = bench();
      expect(
        () => b.engine.value(0, give: 50),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message,
            'message',
            'gerak: value give requires min or max',
          ),
        ),
      );
      expect(() => b.engine.value(0, min: 10, max: 5), throwsRangeError);
      expect(() => b.engine.value(0, min: double.nan), throwsRangeError);
      expect(() => b.engine.value(0, max: double.infinity), throwsRangeError);
      expect(() => b.engine.value(0, min: 0, give: 0), throwsRangeError);
      expect(() => b.engine.value(0, min: 0, give: -5), throwsRangeError);
      expect(
        () => b.engine.value(0, min: 0, give: double.nan),
        throwsRangeError,
      );
      expect(() => b.engine.value(double.nan, min: 0), throwsRangeError);

      final v = b.engine.value(0, min: 0, max: 100);
      expect(() => v.set(double.nan), throwsRangeError);
      expect(() => v.set(double.infinity), throwsRangeError);
    });
  });
}
