import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

final _bouncy = SpringToParams(
  to: const {'v': 1},
  spring: SpringOptions.feel(ms: 500, bounce: 0.2),
);

/// The speed a run starting in `lane` now is given for `v`.
double startSpeed(Element<Node> el, {String? lane}) {
  late double speed;
  el.run(
    Move<Null>((t, start, _, _) {
      if (t == 0) speed = start.speed['v']!;
      return t < 100 ? {'v': start.pose['v']!} : null;
    }),
    null,
    lane: lane,
  );
  return speed;
}

void main() {
  group('a smoothed value sent on in the tick it jumped', () {
    test('sets off from where it jumped to, at rest', () {
      final b = bench();
      final shown = b.engine.value(1);
      final smoothed = b.engine.smooth(shown);
      b.clock.to(1000);

      shown
        ..set(0, jump: true)
        ..set(1);

      expect(smoothed.current, 0);
      expect(smoothed.speed, 0);
      final values = [
        for (final time in everyMs(1001, 2500))
          () {
            b.clock.to(time);
            return smoothed.current;
          }(),
      ];
      expect(values.first, closeTo(0, 0.01));
      expect(largestStep(values), lessThan(0.02));
      expect(values.last, closeTo(1, 1e-3));
    });

    test('tells its watchers as on any other way', () {
      final b = bench();
      final shown = b.engine.value(1);
      final smoothed = b.engine.smooth(shown);
      final seen = <double>[];
      b.engine.watch(smoothed, seen.add);
      b.clock.to(1000);
      seen.clear();

      shown
        ..set(0, jump: true)
        ..set(1);
      drive(b.clock, [for (var t = 1016.0; t < 1200; t += 16) t]);

      expect(seen, hasLength(greaterThan(5)));
      expect(seen.first, lessThan(0.1));
    });

    test('sets off from there on a fling too', () {
      final b = bench();
      final shown = b.engine.value(1);
      final smoothed = b.engine.smooth(shown);
      b.clock.to(1000);

      shown
        ..set(0, jump: true)
        ..flingTo(speed: 500);

      expect(smoothed.current, 0);
      b.clock.to(1001);
      expect(smoothed.current, closeTo(0, 0.5));
    });
  });

  group('a run that starts in the tick another one jumped', () {
    test('springs from the new place at rest after a set', () {
      final b = bench();
      final el = b.engine.element(Node('count'), const {'v': 1});
      b.clock.to(500);

      el
        ..set(const {'v': 0})
        ..run(springTo, _bouncy);

      final values = [
        for (final time in everyMs(501, 1500))
          () {
            b.clock.to(time);
            return el.inspect().pose['v']!;
          }(),
      ];
      expect(values.every((v) => v >= 0), isTrue);
      expect(values.every((v) => v < 1.1), isTrue);
      expect(values.last, closeTo(1, 1e-2));
    });

    test('so does one that starts less than a ms later', () {
      final b = looseBench();
      final el = b.engine.element(Node('count'), const {'v': 1});
      b.clock
        ..set(500)
        ..frame();
      el.set(const {'v': 0});
      b.clock.set(500.4);
      expect(startSpeed(el), 0);
    });

    test('takes the speed of a move that jumped and went on', () {
      final b = bench();
      final el = b.engine.element(Node('a'), const {'v': 0});
      b.clock.to(500);
      el.run(
        Move<Null>((t, _, _, _) => t < 300 ? {'v': 100 + t * 2} : null),
        null,
      );
      expect(startSpeed(el), closeTo(2000, 1e-6));
    });

    test('keeps the speed of what did not jump', () {
      final b = bench();
      final el = b.engine.element(Node('a'), const {'v': 0, 'w': 0});
      el.run(
        Move<Null>((t, _, _, _) => t < 3000 ? {'v': t, 'w': t} : null),
        null,
      );
      b.clock.to(500);
      el.set(const {'w': 7});
      expect(startSpeed(el), closeTo(1000, 1e-6));
    });

    test('hears of a jump in a lane below its own', () {
      final b = bench();
      final el = b.engine.element(Node('a'), const {'v': 1})
        ..lane('over', mode: LaneMode.replace);
      b.clock.to(500);
      el.set(const {'v': 0});
      expect(startSpeed(el, lane: 'over'), 0);
    });

    test('is the same when it is replayed', () {
      final b = bench();
      final node = Node('count');
      final recording = record(b.engine);
      final el = b.engine.element(node, const {'v': 1});
      final times = everyMs(0, 400);
      drive(b.clock, times, {
        100: () => el
          ..set(const {'v': 0})
          ..run(springTo, _bouncy),
      });
      recording.stop();

      final clock = ManualClock(0);
      final writer = CollectingWriter<Node>(clock);
      replay(recording.calls, clock: clock, writer: writer, times: times);
      for (final time in [101.0, 120.0, 200.0, 400.0]) {
        expect(
          writer.poseAt(node, time)!['v'],
          b.writer.poseAt(node, time)!['v'],
        );
      }
    });

    test("doesn't show in the element's own speeds", () {
      final b = bench();
      final el = b.engine.element(Node('a'), const {'v': 0});
      b.clock.to(500);
      el.set(const {'v': 300});
      expect(el.speeds()['v'], 0);
      expect(el.inspect().speeds['v'], 0);
    });
  });
}
