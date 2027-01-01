import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

void main() {
  group('engine.watchAny', () {
    test('hears once a frame, whichever of its signals changed', () {
      final b = bench();
      final turn = b.engine.value(0);
      final near = b.engine.value(5);
      final heard = <List<double>>[];
      b.engine.watchAny([turn, near], heard.add);
      b.clock.to(16);
      expect(heard, [
        [0, 5],
      ]);

      turn
        ..set(10)
        ..set(20);
      near.set(4);
      b.clock.to(32);
      near.set(3);
      b.clock
        ..to(48)
        ..to(64);
      expect(heard, [
        [0, 5],
        [20, 4],
        [20, 3],
      ]);
    });

    test('takes values, smoothed values, an element and the time', () {
      final b = bench();
      final turn = b.engine.value(0);
      final smoothed = b.engine.smooth(turn);
      final el = b.engine.element(Node('card'), const {'x': 0, 'y': 0});
      var heard = 0;
      b.engine.watchAny([smoothed, el.signal('x')], (values) {
        heard += 1;
        expect(values, [smoothed.current, el.signal('x').current]);
      });
      b.clock.to(16);
      el.easeTo({'y': 100}, ms: 30);
      b.clock.to(32);
      expect(heard, 1, reason: 'only y moved');

      turn.set(1);
      el.easeTo({'x': 100}, ms: 30);
      b.clock
        ..to(40)
        ..to(48);
      expect(heard, 3);
      while (b.clock.pending()) {
        b.clock.step(16);
      }
      expect(smoothed.current, closeTo(1, 1e-3));
    });

    test('stops when told, and when it throws', () {
      final b = bench();
      final turn = b.engine.value(0);
      var heard = 0;
      final stop = b.engine.watchAny([turn], (_) => heard += 1);
      b.clock.to(16);
      stop();
      turn.set(1);
      b.clock.to(32);
      expect(heard, 1);

      b.engine.watchAny([turn], (_) => throw StateError('no'));
      expect(() => b.clock.to(48), throwsStateError);
      turn.set(2);
      b.clock.to(64);
    });

    test('takes only signals of its own engine', () {
      final b = bench();
      final other = bench().engine.value(0);
      expect(() => b.engine.watchAny([other], (_) {}), throwsArgumentError);
    });
  });
}
