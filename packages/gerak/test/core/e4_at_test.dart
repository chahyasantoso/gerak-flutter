import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

const Pose rest = {'x': 0};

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
  group('E4: a run with a later `at` starts exactly then', () {
    test('six runs staggered by 80 ms each start at their time to the ms', () {
      final b = bench();
      final nodes = [for (var i = 0; i < 6; i += 1) Node('card-$i')];
      for (var i = 0; i < nodes.length; i += 1) {
        b.engine.element(nodes[i], rest).run(tick, 0.1, at: i * 80.0);
      }
      drive(b.clock, everyMs(0, 600));

      for (var i = 0; i < nodes.length; i += 1) {
        final node = nodes[i];
        final at = i * 80.0;
        if (at > 0) expect(read(b.writer, node, 'x', at - 1, rest), equals(0));
        expect(read(b.writer, node, 'x', at, rest), equals(0));
        expect(read(b.writer, node, 'x', at + 5, rest), closeTo(0.5, 5e-10));
      }
    });

    test('an `at` earlier than now starts now on an element already drawn', () {
      final b = bench();
      final node = Node('late');
      final el = b.engine.element(node, rest);
      b.clock.to(0);
      b.clock.to(100);
      el.run(tick, 0.1, at: 40);
      drive(b.clock, everyMs(100, 200));

      expect(read(b.writer, node, 'x', 110, rest), closeTo(1, 5e-10));
    });

    test(
      'an `at` earlier than now starts there on a fresh element with an empty lane',
      () {
        final b = bench();
        final node = Node('flake');
        b.clock.to(100);
        b.engine.element(node, rest).run(tick, 0.1, at: 40);
        b.clock.to(100);
        drive(b.clock, everyMs(100, 200));

        expect(read(b.writer, node, 'x', 100, rest), closeTo(6, 5e-10));
        expect(read(b.writer, node, 'x', 110, rest), closeTo(7, 5e-10));
      },
    );

    test(
      'a fresh element starts a looped move in the past even at clock 0',
      () {
        final b = bench();
        final node = Node('snow');
        b.engine
            .element(node, const {'y': 0})
            .run(
              loop(easeTo, ms: 1000),
              const EaseToParams(
                to: {'y': 100},
                ms: 1000,
                ease: Eases.linear,
              ),
              at: -400,
            );
        b.clock.to(0);

        expect(read(b.writer, node, 'y', 0, const {'y': 0}), closeTo(40, 1e-6));
      },
    );

    test(
      'a fresh element created mid-frame still honors an initial past `at`',
      () {
        final clock = _MidFrameClock(100);
        final writer = CollectingWriter<Node>(clock);
        final engine = createEngine(clock: clock, writer: writer);
        final node = Node('mid-frame-flake');
        final el = engine.element(node, rest);
        el.run(tick, 0.1, at: 40);

        expect(writer.poseAt(node, 100)!['x'], closeTo(6, 5e-10));

        // A subsequent run on the same non-empty lane clamps to now.
        el.run(tick, 0.2, at: 20);
        clock.inner.step(10);
        expect(writer.poseAt(node, 110)!['x'], closeTo(8, 5e-10));
      },
    );

    test(
      'an `at` earlier than now starts now when the lane already has a run',
      () {
        final b = bench();
        final node = Node('scheduled');
        b.clock.to(100);
        final el = b.engine.element(node, rest);
        el.run(tick, 0.1, at: 150);
        el.run(tick, 0.1, at: 40);
        drive(b.clock, everyMs(100, 200));

        expect(read(b.writer, node, 'x', 100, rest), equals(0));
        expect(read(b.writer, node, 'x', 110, rest), closeTo(1, 5e-10));
      },
    );

    test(
      'before a run starts, change replaces its params and stop cancels it',
      () {
        final b = bench();
        final changed = Node('changed');
        final cancelled = Node('cancelled');
        final first = b.engine.element(changed, rest).run(tick, 0.1, at: 100);
        final second = b.engine
            .element(cancelled, rest)
            .run(tick, 0.1, at: 100);
        drive(b.clock, everyMs(0, 200), {
          50: () {
            first.change(0.3);
            second.stop();
          },
        });

        expect(read(b.writer, changed, 'x', 99, rest), equals(0));
        expect(read(b.writer, changed, 'x', 110, rest), closeTo(3, 5e-10));
        expect(read(b.writer, cancelled, 'x', 200, rest), equals(0));
      },
    );
  });
}
