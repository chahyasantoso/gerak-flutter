import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

final class _CountingClock implements Clock {
  final ManualClock manual;
  int scheduledCount = 0;
  _CountingClock(this.manual);

  @override
  double now() => manual.now();

  @override
  void schedule(void Function() tick) {
    scheduledCount += 1;
    manual.schedule(tick);
  }
}

Matcher throwsWith(String text) => throwsA(
  predicate((Object? e) => e.toString().contains(text), 'error with "$text"'),
);

void main() {
  group(
    'E33: engine.draw() draws at now without clearing a scheduled tick',
    () {
      test('writes what the next tick would, flushes, and emits no call', () {
        final clock = ManualClock(0);
        final writer = CollectingWriter<String>(clock);
        final engine = createEngine(clock: clock, writer: writer);
        final calls = <Call<String>>[];
        engine.onCall(calls.add);

        final el = engine.element('a', {'x': 0});
        el.run(slide, const SlideParams({'x': 100}, 100));
        calls.clear();

        clock.set(50);
        engine.draw();

        expect(writer.poseAt('a', 50)?['x'], closeTo(50, 5e-7));
        expect(writer.flushes, equals([50]));
        expect(calls, isEmpty);
      });

      test(
        'leaves exactly one tick waiting when a tick is already scheduled',
        () {
          final manual = ManualClock(0);
          final clock = _CountingClock(manual);
          final writer = CollectingWriter<String>(clock);
          final engine = createEngine(clock: clock, writer: writer);
          final el = engine.element('a', {'x': 0});
          el.run(slide, const SlideParams({'x': 100}, 100));

          expect(clock.scheduledCount, equals(1));
          expect(manual.pending(), isTrue);

          manual.set(25);
          engine.draw();

          expect(clock.scheduledCount, equals(1));
          expect(manual.pending(), isTrue);
          expect(writer.poseAt('a', 25)?['x'], closeTo(15.625, 5e-7));
        },
      );

      test('keeps the loop running when called mid-motion and leaves it idle when nothing moves', () {
        final clock = ManualClock(0);
        final writer = CollectingWriter<String>(clock);
        final engine = createEngine(clock: clock, writer: writer);
        final el = engine.element('a', {'x': 0});
        clock.step(16);
        expect(clock.pending(), isFalse);

        engine.draw();
        expect(clock.pending(), isFalse);

        el.run(slide, const SlideParams({'x': 100}, 100));
        clock.step(50);
        clock.set(70);
        engine.draw();
        final mid = writer.poseAt('a', 70)?['x'] ?? 0;
        expect(mid, greaterThan(writer.poseAt('a', 66)?['x'] ?? 0));
        expect(mid, lessThan(100));
        expect(clock.pending(), isTrue);
        clock.to(120);
        expect(writer.poseAt('a', 120)?['x'], equals(100));
        clock.step(16);
        expect(clock.pending(), isFalse);
      });

      test('recovers from a throwing move the same way a tick does', () {
        final clock = ManualClock(0);
        final writer = CollectingWriter<String>(clock);
        final engine = createEngine(clock: clock, writer: writer);
        final a = engine.element('a', {'x': 0});
        final b = engine.element('b', {'x': 0});
        a.run(
          Move<Object?>((t, _, _, _) {
            if (t > 10) throw StateError('boom');
            return {'x': t};
          }),
          null,
        );
        b.run(slide, const SlideParams({'x': 100}, 100));

        clock.set(50);
        expect(() => engine.draw(), throwsWith('boom'));
        expect(writer.poseAt('b', 50)?['x'], closeTo(50, 5e-7));
        expect(writer.flushes, equals([50]));

        clock.set(60);
        expect(() => engine.draw(), returnsNormally);
        expect(writer.poseAt('b', 60)?['x'], closeTo(64.8, 5e-7));
      });
    },
  );
}
