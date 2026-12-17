import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

final class _MidFrameClock implements FrameAwareClock {
  final ManualClock inner;
  @override
  bool midFrame = true;

  _MidFrameClock([double start = 0]) : inner = ManualClock(start);

  @override
  double now() => inner.now();

  @override
  void schedule(void Function() tick) => inner.schedule(tick);
}

void main() {
  group('engine.after', () {
    test('fires once at or after delay, advancing ticks until due', () {
      final b = bench();
      final firedAt = <double>[];
      b.engine.after(50, () => firedAt.add(b.clock.now()));

      expect(firedAt, isEmpty);
      expect(b.clock.pending(), isTrue);

      for (var t = 16.0; t <= 96.0; t += 16.0) {
        b.clock.to(t);
      }

      expect(firedAt, equals([64.0]));
      expect(b.clock.pending(), isFalse);
    });

    test('zero delay fires on the next draw tick, never synchronously', () {
      final clock = _MidFrameClock(100);
      final writer = CollectingWriter<Node>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      var count = 0;

      engine.after(0, () => count += 1);
      expect(count, 0);
      expect(clock.inner.pending(), isTrue);

      clock.inner.step(0);
      expect(count, 1);
      clock.inner.step(16);
      expect(count, 1);
    });

    test('can be cancelled before it fires', () {
      final b = bench();
      var fired = false;
      final cancel = b.engine.after(40, () => fired = true);
      b.clock.to(20);
      cancel();
      b.clock.to(60);

      expect(fired, isFalse);
    });

    test('allows cancelling or scheduling another timer from a callback', () {
      final b = bench();
      final log = <String>[];
      late final void Function() cancelSecond;
      b.engine.after(20, () {
        log.add('first@${b.clock.now().round()}');
        cancelSecond();
        b.engine.after(30, () => log.add('chained@${b.clock.now().round()}'));
      });
      cancelSecond = b.engine.after(20, () => log.add('second'));

      for (var t = 10.0; t <= 70.0; t += 10.0) {
        b.clock.to(t);
      }

      expect(log, equals(['first@20', 'chained@50']));
    });

    test('starts motion in callback and is captured by record/replay', () {
      final b = bench();
      final node = Node('card');
      final recording = record(b.engine);
      final el = b.engine.element(node, const {'x': 0});
      b.engine.after(40, () {
        el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 100));
      });

      final times = everyMs(0, 200);
      drive(b.clock, times);
      recording.stop();

      final replayedClock = ManualClock(0);
      final replayedWriter = CollectingWriter<Node>(replayedClock);
      replay(
        recording.calls,
        clock: replayedClock,
        writer: replayedWriter,
        times: times,
      );

      expect(b.writer.poseAt(node, 140)!['x'], closeTo(100, 1e-9));
      expect(replayedWriter.poseAt(node, 140)!['x'], closeTo(100, 1e-9));
    });

    test('does not fire after dispose and rejects invalid delays', () {
      final b = bench();
      var fired = false;
      b.engine.after(20, () => fired = true);
      b.engine.dispose();
      b.clock.to(100);
      expect(fired, isFalse);

      final noop = b.engine.after(10, () => fired = true);
      noop();
      expect(fired, isFalse);

      expect(() => b.engine.after(-1, () {}), throwsRangeError);
      expect(() => b.engine.after(double.nan, () {}), throwsRangeError);
      expect(() => b.engine.after(double.infinity, () {}), throwsRangeError);
    });
  });
}
