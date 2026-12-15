import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

void main() {
  group('E6: a finished run leaves its last pose; a removed element exits, then leaves', () {
    test('after a run returns null its last pose stays', () {
      final b = bench();
      final node = Node('placed');
      const Pose rest = {'x': 0};
      b.engine
          .element(node, rest)
          .run(slide, const SlideParams({'x': 50}, 100));
      drive(b.clock, everyMs(0, 400));

      expect(read(b.writer, node, 'x', 50, rest), greaterThan(5));
      expect(b.writer.poseAt(node, 150)?['x'], equals(50));
      expect(b.writer.poseAt(node, 400)?['x'], equals(50));
    });

    test('stop freezes a run where it is', () {
      final b = bench();
      final node = Node('frozen');
      const Pose rest = {'x': 0};
      final run = b.engine.element(node, rest).run(tick, 0.1);
      drive(b.clock, everyMs(0, 300), {100: () => run.stop()});

      expect(read(b.writer, node, 'x', 100, rest), closeTo(10, 5e-10));
      expect(read(b.writer, node, 'x', 300, rest), closeTo(10, 5e-10));
      expect(b.clock.pending(), isFalse);
    });

    test("a finished run's pose stays as its lane's rest until the lane is released", () {
      final b = bench();
      final node = Node('hover-rest');
      const Pose rest = {'x': 0};
      final el = b.engine.element(node, rest);
      el.lane('hover', mode: LaneMode.replace, order: 1);
      el.run(hold, const <String, double>{'x': 20});
      el.run(slide, const SlideParams({'x': 60}, 100), lane: 'hover');
      drive(b.clock, everyMs(0, 1000), {
        800: () => el.release('hover', ms: 100),
      });

      expect(read(b.writer, node, 'x', 500, rest), equals(60));
      expect(read(b.writer, node, 'x', 799, rest), equals(60));
      expect(read(b.writer, node, 'x', 1000, rest), equals(20));
    });

    test('an exit plays over the lanes below it, which keep moving', () {
      final b = bench();
      final node = Node('shaking-exit');
      const Pose rest = {'x': 0, 'opacity': 1};
      final el = b.engine.element(node, rest);
      el.lane('wobble', mode: LaneMode.add);
      el.run(shake, const ShakeParams(10, 200), lane: 'wobble');
      drive(b.clock, everyMs(0, 400), {100: () => el.removeWith(fade, 200.0)});

      expect(read(b.writer, node, 'x', 150, rest), closeTo(-10, 5e-10));
      expect(read(b.writer, node, 'x', 250, rest), closeTo(10, 5e-10));
      expect(read(b.writer, node, 'opacity', 200, rest), closeTo(0.5, 5e-10));
      expect(
        b.writer.detached.where((entry) => identical(entry.node, node)),
        hasLength(1),
      );
    });

    test('after an exit the writer is told to detach the node once, and writes it no more', () {
      final b = bench();
      final node = Node('leaving');
      const Pose rest = {'x': 0, 'opacity': 1};
      b.engine.element(node, rest).removeWith(fade, 100.0);
      drive(b.clock, everyMs(0, 300));

      final detached = b.writer.detached
          .where((entry) => identical(entry.node, node))
          .toList();
      expect(detached, hasLength(1));
      final when = detached.isEmpty ? double.nan : detached[0].time;
      expect(when, greaterThanOrEqualTo(100));
      expect(when, lessThanOrEqualTo(102));
      expect(read(b.writer, node, 'opacity', 50, rest), closeTo(0.5, 5e-10));
      expect(
        b.writer.writes.where((w) => identical(w.node, node) && w.time > when),
        isEmpty,
      );
    });

    test(
      'an element removed without an exit is detached once at the next frame',
      () {
        final b = bench();
        final node = Node('gone');
        b.engine.element(node, {'x': 0}).remove();
        drive(b.clock, everyMs(0, 20));

        final detached = b.writer.detached
            .where((entry) => identical(entry.node, node))
            .toList();
        expect(detached, hasLength(1));
        expect(detached[0].time, lessThanOrEqualTo(1));
      },
    );
  });
}
