import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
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
