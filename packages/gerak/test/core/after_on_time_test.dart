import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

const _over = EaseToParams(to: {'x': 100}, ms: 200, ease: Eases.linear);

/// Frames 16 ms apart up to [end]: none is at a whole 100 ms before 400.
List<double> _frames(double end) => [
  for (var time = 16.0; time <= end; time += 16) time,
];

void main() {
  group('what engine.after starts begins when it was due', () {
    test('a run is where one started ahead for that time is', () {
      final b = bench();
      final late = Node('late');
      final ahead = Node('ahead');
      final el = b.engine.element(late, const {'x': 0});
      b.engine.element(ahead, const {'x': 0}).run(easeTo, _over, at: 100);
      b.engine.after(100, () => el.run(easeTo, _over));

      for (final time in _frames(400)) {
        b.clock.to(time);
        expect(
          b.writer.poseAt(late, time)!['x'],
          closeTo(b.writer.poseAt(ahead, time)!['x']!, 1e-9),
          reason: 'at $time',
        );
      }
    });

    test('timers that start timers do not add up the waits for a frame', () {
      final b = bench();
      final heard = <double>[];
      void next() {
        heard.add(b.engine.time().current);
        if (heard.length < 4) b.engine.after(100, next);
      }

      b.engine.after(100, next);
      _frames(500).forEach(b.clock.to);
      expect(heard, [100, 200, 300, 400]);
    });

    test('in the order they were due, also when asked for the other way', () {
      final b = bench();
      final heard = <String>[];
      b.engine
        ..after(12, () => heard.add('second'))
        ..after(12, () => heard.add('third'))
        ..after(4, () => heard.add('first'));
      b.clock.to(16);
      expect(heard, ['first', 'second', 'third']);
    });

    test('but never before a frame that was drawn', () {
      final b = bench();
      final heard = <double>[];
      b.clock.to(16);
      // Asked for on the frame at 16 and due on it too, so it waits for the one at 48.
      b.engine.after(20, () {
        b.engine.after(0, () => heard.add(b.engine.time().current));
      });
      b.clock
        ..to(48)
        ..to(64);
      expect(heard, [48]);
    });

    test('nor before what was asked for since', () {
      final b = looseBench();
      final shown = b.engine.value(0);
      final smoothed = b.engine.smooth(shown);
      final el = b.engine.element(Node('card'), const {'x': 0});
      b.clock
        ..set(16)
        ..frame();
      b.engine.after(4, () {
        shown.set(1);
        el.springTo({'x': 50});
      });
      b.clock.set(28);
      shown.set(2);
      el.springTo({'x': 100});
      b.clock
        ..set(32)
        ..frame();
      expect(shown.current, 1);
      for (var time = 48.0; time < 2000; time += 16) {
        b.clock
          ..set(time)
          ..frame();
      }
      expect(smoothed.current, closeTo(1, 1e-3));
      expect(el.inspect().pose['x'], closeTo(50, 1e-3));
    });

    test('a value set by one is set at that time too', () {
      final b = bench();
      final shown = b.engine.value(0);
      final smoothed = b.engine.smooth(shown);
      final exact = bench();
      final exactShown = exact.engine.value(0);
      final exactSmoothed = exact.engine.smooth(exactShown);
      b.engine.after(100, () => shown.set(1));
      exact.clock.to(100);
      exactShown.set(1);
      for (final time in _frames(600)) {
        b.clock.to(time);
        if (time > 100) exact.clock.to(time);
        expect(smoothed.current, closeTo(exactSmoothed.current, 1e-9));
      }
    });

    test('is recorded at that time, so a replay draws the same', () {
      final b = bench();
      final node = Node('card');
      final recording = record(b.engine);
      final el = b.engine.element(node, const {'x': 0});
      b.engine.after(100, () => el.run(easeTo, _over));
      final times = _frames(400);
      times.forEach(b.clock.to);
      recording.stop();

      expect(recording.calls.whereType<RunCall<Node>>().single.time, 100);
      final clock = ManualClock(0);
      final writer = CollectingWriter<Node>(clock);
      replay(recording.calls, clock: clock, writer: writer, times: times);
      for (final time in times) {
        expect(
          writer.poseAt(node, time)!['x'],
          closeTo(b.writer.poseAt(node, time)!['x']!, 1e-9),
        );
      }
    });

    test('a rewind to between that time and the frame keeps it', () {
      final b = bench(history: 1000);
      final heard = <double>[];
      final el = b.engine.element(Node('card'), const {'x': 0});
      b.engine.after(100, () {
        heard.add(b.engine.time().current);
        el.run(easeTo, _over);
      });
      b.clock
        ..to(90)
        ..to(120)
        ..to(150);
      b.engine
        ..rewindTo(110)
        ..resume();
      expect(el.inspect().pose['x'], closeTo(5, 1e-9));
      b.clock
        ..to(160)
        ..to(200);
      expect(heard, [100]);

      b.engine
        ..rewindTo(95)
        ..resume();
      b.clock.to(260);
      expect(heard, [100, 100]);
    });

    test('a timer that disposes the engine ends the draw', () {
      final b = bench();
      b.engine.element(Node('card'), const {'x': 0});
      b.engine.after(10, b.engine.dispose);
      final writes = b.writer.writes.length;
      b.clock.to(16);
      expect(b.writer.writes, hasLength(writes));
    });
  });
}
