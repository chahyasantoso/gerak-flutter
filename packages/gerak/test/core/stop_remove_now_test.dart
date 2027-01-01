import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

void main() {
  group('element.stop', () {
    test(
      'stops the runs in one lane where they are, and leaves the others',
      () {
        final b = bench();
        final el = b.engine.element(Node('card'), const {'x': 0, 'y': 0});
        el.lane('tilt', mode: LaneMode.add);
        el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 400));
        el.run(
          easeTo,
          const EaseToParams(to: {'y': 100}, ms: 400),
          lane: 'tilt',
        );
        for (var t = 0; t < 200; t += 16) {
          b.clock.step(16);
        }
        el.stop(lane: 'main');
        final x = b.writer.writes.last.pose['x']!;
        for (var t = 0; t < 400; t += 16) {
          b.clock.step(16);
        }
        final last = b.writer.writes.last.pose;
        expect(last['x'], closeTo(x, 1e-9));
        expect(last['y'], closeTo(100, 1e-9));
        expect(
          el.runs().map((r) => (r.lane, r.state)).toList(),
          contains(('main', RunStatus.stopped)),
        );
      },
    );

    test('with no lane stops them all, so nothing is left moving', () {
      final b = bench();
      final el = b.engine.element(Node('card'), const {'x': 0});
      el.run(springTo, const SpringToParams(to: {'x': 100}));
      b.clock.step(48);
      el.stop();
      b.clock.step(16);
      expect(b.clock.pending(), isFalse);
    });
  });

  group('element.stop(waiting: true)', () {
    test('calls off what has not begun, and what moves goes on', () {
      final b = bench();
      final el = b.engine.element(Node('card'), const {'x': 0, 'y': 0})
        ..run(easeTo, const EaseToParams(to: {'y': 50}, ms: 400))
        ..run(easeTo, const EaseToParams(to: {'x': 100}, ms: 100), at: 200);
      b.clock.step(100);
      el
        ..stop(waiting: true)
        ..run(easeTo, const EaseToParams(to: {'x': 40}, ms: 50));
      for (var t = 100; t < 600; t += 10) {
        b.clock.step(10);
      }
      expect(el.inspect().pose, {'x': 40.0, 'y': 50.0});
      expect(b.clock.pending(), isFalse);
    });

    test('only in the lane it is given', () {
      final b = bench();
      const later = EaseToParams(to: {'x': 100}, ms: 100);
      final el = b.engine.element(Node('card'), const {'x': 0})
        ..lane('over', mode: LaneMode.add)
        ..run(easeTo, later, at: 50)
        ..run(easeTo, later, at: 50, lane: 'over')
        ..stop(lane: 'over', waiting: true);
      b.clock
        ..step(50)
        ..step(300);
      expect(el.inspect().pose['x'], 100);
    });

    test('leaves an exit that waits to stay', () {
      final b = bench();
      const out = EaseToParams(to: {'opacity': 0}, ms: 100);
      final el = b.engine.element(Node('card'), const {'opacity': 1})
        ..removeWith(easeTo, out, at: 50)
        ..stop(waiting: true);
      b.clock
        ..step(50)
        ..step(50);
      expect(el.inspect().pose['opacity'], inExclusiveRange(0, 1));
    });

    test('is replayed as the runs it stopped', () {
      final b = bench();
      final node = Node('card');
      final recording = record(b.engine);
      b.engine.element(node, const {'x': 0})
        ..run(easeTo, const EaseToParams(to: {'x': 100}, ms: 100), at: 50)
        ..stop(waiting: true);
      b.clock.step(300);
      recording.stop();
      final clock = ManualClock(0);
      final writer = CollectingWriter<Node>(clock);
      replay(
        recording.calls,
        clock: clock,
        writer: writer,
        times: [for (var t = 0.0; t <= 300; t += 10) t],
      );
      expect(writer.poseAt(node, 300), {'x': 0.0});
    });
  });

  group('element.remove(now: true)', () {
    test('cuts an exit short: the element goes on the next frame', () {
      final b = bench();
      final node = Node('sheet');
      final el = b.engine.element(node, const {'opacity': 1});
      el.removeWith(easeTo, const EaseToParams(to: {'opacity': 0}, ms: 1000));
      b.clock.step(100);
      expect(b.writer.detached, isEmpty);
      el.remove(now: true);
      b.clock.step(16);
      expect(b.writer.detached.map((d) => d.node), [node]);
    });

    test('a plain remove still leaves the exit to play', () {
      final b = bench();
      final el = b.engine.element(Node('sheet'), const {'opacity': 1});
      el.removeWith(easeTo, const EaseToParams(to: {'opacity': 0}, ms: 1000));
      b.clock.step(100);
      el.remove();
      b.clock.step(16);
      expect(b.writer.detached, isEmpty);
    });
  });
}
