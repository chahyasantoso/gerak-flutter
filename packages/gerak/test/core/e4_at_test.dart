import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

const Pose rest = {'x': 0};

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

    test('an `at` earlier than now starts now', () {
      final b = bench();
      final node = Node('late');
      b.clock.to(100);
      b.engine.element(node, rest).run(tick, 0.1, at: 40);
      drive(b.clock, everyMs(100, 200));

      expect(read(b.writer, node, 'x', 110, rest), closeTo(1, 5e-10));
    });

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
