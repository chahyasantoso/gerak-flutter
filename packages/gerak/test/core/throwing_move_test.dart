import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

void main() {
  group('a move that throws when the engine first calls it', () {
    test(
      'throws from run and leaves nothing behind, so later calls still work',
      () {
        final b = bench();
        final node = Node('survivor');
        final el = b.engine.element(node, {'x': 0});
        final broken = Move<Object?>((_, _, _, _) => throw StateError('boom'));

        expect(
          () => el.run(broken, null),
          throwsA(predicate((Object? e) => e.toString().contains('boom'))),
        );
        final v = b.engine.value(0);
        expect(() => v.set(1), returnsNormally);
        el.run(hold, const <String, double>{'x': 5});
        drive(b.clock, everyMs(0, 20));

        expect(read(b.writer, node, 'x', 20, {'x': 0}), equals(5));
      },
    );
  });
}
