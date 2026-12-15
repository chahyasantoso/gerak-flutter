import 'package:test/test.dart';

import '../support/bench.dart';

void main() {
  group('a new element', () {
    test(
      'gets its rest pose at once, so it never shows at its layout place',
      () {
        final b = bench();
        final node = Node('new');
        b.clock.to(40);
        b.engine.element(node, {'x': 0, 'y': 120, 'opacity': 0});

        expect(
          [
            for (final w in b.writer.writes) [w.time, w.node, w.pose],
          ],
          equals([
            [
              40,
              node,
              {'x': 0, 'y': 120, 'opacity': 0},
            ],
          ]),
        );
      },
    );
  });
}
