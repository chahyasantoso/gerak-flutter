import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

const far = SpringToParams(to: {'x': 1000});
const rest = {'x': 0.0};

/// Whether the engine still has [element].
bool shows(Bench b, Element<Node> element) =>
    b.engine.inspectAll().any((info) => identical(info.node, element.node));

void main() {
  group('Engine.rewindTo', () {
    test('shows every pose it wrote, in any order', () {
      final b = bench(history: 2000);
      final node = Node('a');
      final a = b.engine.element(node, rest)..run(springTo, far);
      drive(b.clock, frames(60, 1000), {
        300: () => a.run(springTo, const SpringToParams(to: {'x': -200})),
        500: () => a.run(kick, const KickParams(speed: {'x': 900}), lane: 'k'),
      });
      final wrote = {
        for (final time in [800.0, 400.0, 950.0, 100.0, 350.0])
          time: b.writer.poseAt(node, time)!,
      };
      // The writes land on frames: show each at the frame it was written.
      for (final time in wrote.keys) {
        final frame = b.writer.writes
            .lastWhere((w) => w.time <= time && w.time <= 1000)
            .time;
        expect(b.engine.rewindTo(frame), frame);
        expect(
          b.writer.writes.last.pose['x'],
          closeTo(wrote[time]!['x']!, 1e-9),
        );
      }
    });

    test('holds the engine and its time where it is', () {
      final b = bench(history: 1000);
      final a = b.engine.element(Node('a'), rest)..run(springTo, far);
      b.clock.to(200);
      final then = a.inspect().pose['x'];
      b.clock.to(600);
      expect(b.engine.rewinding, isFalse);
      b.engine.rewindTo(200);
      expect(b.engine.rewinding, isTrue);
      b.clock.to(900);
      expect(b.engine.time().current, 200);
      expect(a.inspect().pose['x'], then);
    });

    test('goes no further than its history, its start and now', () {
      final b = bench(history: 500);
      final a = b.engine.element(Node('a'), rest)..run(springTo, far);
      drive(b.clock, frames(60, 300));
      expect(b.engine.rewindTo(-100), 0);
      expect(b.engine.rewindTo(5000), closeTo(300, 17));
      b.engine.resume();
      final from = b.clock.now();
      drive(b.clock, [for (var i = 1; i <= 60; i += 1) from + i * 16]);
      final now = b.engine.time().current;
      expect(b.engine.rewindTo(0), closeTo(now - 500, 1e-9));
      expect(shows(b, a), isTrue);
    });

    test('throws on an engine without a history, and for NaN', () {
      expect(() => bench().engine.rewindTo(0), throwsStateError);
      expect(
        () => bench(history: 100).engine.rewindTo(double.nan),
        throwsRangeError,
      );
      expect(() => bench(history: -1), throwsRangeError);
    });

    test('shows the values as they were', () {
      final b = bench(history: 1000);
      final value = b.engine.value(1);
      final smooth = b.engine.smooth(value);
      final time = b.engine.pausableTime();
      b.clock.to(100);
      value.set(50);
      b.clock.to(200);
      final then = smooth.current;
      time.pause();
      b.clock.to(300);
      value.set(9);
      b.clock.to(400);
      b.engine.rewindTo(200);
      expect(value.current, 50);
      expect(smooth.current, closeTo(then, 1e-9));
      b.engine.rewindTo(150);
      expect(time.running, isTrue);
      expect(time.current, 150);
      b.engine.rewindTo(50);
      expect(value.current, 1);
    });

    test('brings back a node taken out, and hides one not made yet', () {
      final b = bench(history: 1000);
      final early = Node('early'), late = Node('late');
      final a = b.engine.element(early, rest);
      b.clock.to(100);
      a.remove();
      b.clock.to(200);
      b.engine.element(late, rest);
      b.clock.to(300);
      expect(b.writer.detached.single.node, early);
      expect(b.writer.detached.single.keep, isTrue);

      b.engine.rewindTo(50);
      expect([for (final e in b.engine.inspectAll()) e.node], [early]);
      expect(b.writer.writes.last.node, early);
      expect(b.writer.detached.last.node, late);
      expect(b.writer.detached.last.keep, isTrue);

      b.engine.rewindTo(250);
      expect([for (final e in b.engine.inspectAll()) e.node], [late]);
    });

    test('lets a node go for good once no rewind can bring it back', () {
      final b = bench(history: 500);
      final node = Node('a');
      final a = b.engine.element(node, rest);
      b.clock.to(100);
      a.remove();
      drive(b.clock, frames(60, 1000).where((time) => time > 100).toList());
      expect([for (final d in b.writer.detached) d.keep], [true, false]);
      expect(b.writer.detached.last.time, closeTo(600, 40));
    });

    test('leaves a node made again on the same node in place', () {
      final b = bench(history: 500);
      final node = Node('a');
      b.engine.element(node, rest).remove();
      b.clock.to(100);
      b.engine.element(node, const {'x': 7});
      drive(b.clock, frames(60, 1000).where((time) => time > 100).toList());
      expect(b.writer.detached.where((d) => !d.keep), isEmpty);
    });
  });

  group('Engine.resume', () {
    test('goes on at the pose and speed shown', () {
      final b = bench(history: 1000);
      final a = b.engine.element(Node('a'), rest)..run(springTo, far);
      b.clock.to(100);
      final then = a.inspect().pose['x']!;
      b.clock.to(130);
      final after = a.inspect().pose['x']!;
      b.clock.to(500);
      b.engine.rewindTo(100);
      b.clock.to(900);
      b.engine.resume();
      expect(b.engine.rewinding, isFalse);
      expect(a.inspect().pose['x'], closeTo(then, 1e-9));
      b.clock.to(930);
      expect(b.engine.time().current, closeTo(130, 1e-9));
      expect(a.inspect().pose['x'], closeTo(after, 1e-9));
    });

    test('is done by a new run, which starts at the speed shown', () {
      final b = bench(history: 1000);
      final a = b.engine.element(Node('a'), rest)..run(springTo, far);
      b.clock.to(100);
      final then = a.inspect().pose['x']!;
      final speed = a.speeds()['x']!;
      b.clock.to(500);
      b.engine.rewindTo(100);
      a.run(springTo, const SpringToParams(to: {'x': 0}));
      expect(b.engine.rewinding, isFalse);
      expect(a.inspect().pose['x'], closeTo(then, 1e-9));
      b.clock.to(500.1);
      final moved = a.inspect().pose['x']! - then;
      expect(moved / 0.1 * 1000, closeTo(speed, speed.abs() * 0.05));
    });

    test('forgets the runs, sets and elements made after the moment', () {
      final b = bench(history: 1000);
      final late = Node('late');
      final value = b.engine.value(1);
      final a = b.engine.element(Node('a'), rest);
      b.clock.to(100);
      b.clock.to(200);
      a.run(springTo, far);
      value.set(5);
      final made = b.engine.element(late, rest);
      b.clock.to(400);
      b.engine.rewindTo(100);
      b.engine.resume();
      b.clock.to(900);
      expect(a.inspect().pose['x'], 0);
      expect(value.current, 1);
      expect(shows(b, made), isFalse);
      expect(b.writer.detached.last.node, late);
      expect(b.writer.detached.last.keep, isFalse);
    });

    test('leaves an element brought back live, and removable again', () {
      final b = bench(history: 1000);
      final a = b.engine.element(Node('a'), rest);
      b.clock.to(100);
      a.removeWith(throwOut, const ThrowOutParams(vx: 0, vy: -10, ms: 100));
      b.clock.to(300);
      expect(shows(b, a), isFalse);
      b.engine
        ..rewindTo(50)
        ..resume();
      expect(shows(b, a), isTrue);
      a.run(springTo, far);
      b.clock.to(500);
      expect(a.inspect().pose['x'], greaterThan(0));
      a.remove();
      b.clock.to(520);
      expect(shows(b, a), isFalse);
    });

    test('makes timers and cues that went off due again', () {
      final b = bench(history: 1000);
      final heard = <String>[];
      b.engine
        ..onCue((cue) => heard.add(cue.name))
        ..after(200, () => heard.add('timer'))
        ..cue('cue', at: 300);
      b.clock
        ..to(100)
        ..to(200);
      b.engine.after(50, () => heard.add('late timer'));
      b.clock
        ..to(250)
        ..to(300);
      expect(heard, ['timer', 'late timer', 'cue']);
      heard.clear();
      b.engine.rewindTo(100);
      b.clock.to(350);
      expect(heard, isEmpty);
      b.engine.resume();
      b.clock
        ..to(449)
        ..to(450);
      expect(heard, ['timer']);
      b.clock.to(550);
      // The late timer was asked for after the moment gone back to, so it never was.
      expect(heard, ['timer', 'cue']);
    });

    test('can be rewound again, past the moment it went on from', () {
      final b = bench(history: 2000);
      final a = b.engine.element(Node('a'), rest)..run(springTo, far);
      b.clock.to(50);
      final then = a.inspect().pose['x']!;
      b.clock.to(400);
      b.engine
        ..rewindTo(200)
        ..resume();
      b.clock.to(600);
      expect(b.engine.time().current, closeTo(400, 1e-9));
      b.engine.rewindTo(50);
      expect(a.inspect().pose['x'], closeTo(then, 1e-9));
    });

    test('does nothing when the engine is not rewinding', () {
      final calls = <Call<Node>>[];
      final b = bench(history: 100);
      b.engine.onCall(calls.add);
      b.engine.resume();
      expect(calls, isEmpty);
    });
  });

  test('a recorded rewind replays as it was', () {
    final b = bench(history: 1000);
    final node = Node('a');
    final recording = record(b.engine);
    final a = b.engine.element(node, rest);
    final times = frames(60, 1200);
    drive(b.clock, times, {
      0: () => a.run(springTo, far),
      400: () => b.engine.rewindTo(250),
      450: () => b.engine.rewindTo(150),
      500: () => a.run(springTo, const SpringToParams(to: {'x': -300})),
    });
    final clock = ManualClock();
    final again = CollectingWriter<Node>(clock);
    replay(recording.calls, clock: clock, writer: again, times: times);
    for (final time in times) {
      expect(
        again.poseAt(node, time)!['x'],
        closeTo(b.writer.poseAt(node, time)!['x']!, 1e-9),
        reason: 'at $time',
      );
    }
  });
}
