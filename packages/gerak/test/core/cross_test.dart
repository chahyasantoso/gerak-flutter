import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

void main() {
  group('E77: engine.cross', () {
    test('fires once per pass with the direction, never at creation, and treats equality as passed', () {
      final b = bench();
      final v = b.engine.value(0);
      final seen = <Direction>[];
      b.engine.cross(v, 0.5, seen.add);
      expect(seen, isEmpty);

      v.set(0.4);
      expect(seen, isEmpty);
      v.set(0.5);
      expect(seen, equals([Direction.forward]));
      v.set(0.8);
      expect(seen, equals([Direction.forward]));
      v.set(0.5);
      expect(seen, equals([Direction.forward]));
      v.set(0.49);
      expect(seen, equals([Direction.forward, Direction.back]));
      v.set(0.1);
      expect(seen, equals([Direction.forward, Direction.back]));
      v.set(0.9);
      expect(
        seen,
        equals([Direction.forward, Direction.back, Direction.forward]),
      );
    });

    test('fires several points passed in one set ascending going up and descending going down', () {
      final b = bench();
      final v = b.engine.value(0);
      final seen = <String>[];
      b.engine.cross(v, 0.6, (dir) => seen.add('0.6:${dir.name}'));
      b.engine.cross(v, 0.2, (dir) => seen.add('0.2:${dir.name}'));
      b.engine.cross(v, 0.4, (dir) => seen.add('0.4:${dir.name}'));

      v.set(1);
      expect(seen, equals(['0.2:forward', '0.4:forward', '0.6:forward']));

      seen.clear();
      v.set(0);
      expect(seen, equals(['0.6:back', '0.4:back', '0.2:back']));
    });

    test('fires ties at the same point in the order they were added', () {
      final b = bench();
      final v = b.engine.value(0);
      final seen = <String>[];
      b.engine.cross(v, 0.5, (dir) => seen.add('first:${dir.name}'));
      b.engine.cross(v, 0.5, (dir) => seen.add('second:${dir.name}'));
      b.engine.cross(v, 0.5, (dir) => seen.add('third:${dir.name}'));

      v.set(1);
      expect(
        seen,
        equals(['first:forward', 'second:forward', 'third:forward']),
      );

      seen.clear();
      v.set(0);
      expect(seen, equals(['first:back', 'second:back', 'third:back']));
    });

    test('does not stop later listeners when one throws, removes the throwing one, and reports the first error', () {
      final b = bench();
      final v = b.engine.value(0);
      final boom1 = StateError('boom-1');
      final boom2 = StateError('boom-2');
      final seen = <String>[];
      b.engine.cross(v, 0.2, (_) {
        seen.add('0.2');
        throw boom1;
      });
      b.engine.cross(v, 0.4, (_) {
        seen.add('0.4');
        throw boom2;
      });
      b.engine.cross(v, 0.6, (dir) => seen.add('0.6:${dir.name}'));

      expect(() => v.set(1), throwsA(same(boom1)));
      expect(seen, equals(['0.2', '0.4', '0.6:forward']));

      seen.clear();
      v.set(0);
      expect(seen, equals(['0.6:back']));
    });

    test('ignores listeners added during a pass and skips listeners removed before their turn', () {
      final b = bench();
      final v = b.engine.value(0);
      final seen = <String>[];
      void Function()? offLater;
      b.engine.cross(v, 0.2, (dir) {
        seen.add('0.2:${dir.name}');
        offLater?.call();
        b.engine.cross(
          v,
          0.4,
          (addedDir) => seen.add('added:${addedDir.name}'),
        );
      });
      offLater = b.engine.cross(v, 0.6, (dir) => seen.add('0.6:${dir.name}'));

      v.set(1);
      expect(seen, equals(['0.2:forward']));

      seen.clear();
      v.set(0);
      expect(seen, equals(['added:back', '0.2:back']));
    });

    test('fires on a smoothed signal in the tick its sampled value passes, not at set', () {
      final b = bench();
      final v = b.engine.value(0);
      final s = b.engine.smooth(v, stiffness: 100, damping: 20);
      final seen = <({Direction dir, double at, double sample})>[];
      b.engine.cross(s, 0.5, (dir) {
        seen.add((dir: dir, at: b.clock.now(), sample: s.current));
      });

      b.clock.step(16);
      v.set(1);
      expect(seen, isEmpty);

      var ticks = 0;
      while (b.clock.pending() && ticks < 200) {
        b.clock.step(16);
        ticks += 1;
      }
      expect(seen.length, 1);
      expect(seen[0].dir, Direction.forward);
      expect(seen[0].sample, greaterThanOrEqualTo(0.5));
      expect(seen[0].at, greaterThan(16));
    });

    test('reports a throwing listener on a smoothed signal without stopping the others', () {
      final b = bench();
      final v = b.engine.value(0);
      final s = b.engine.smooth(v, stiffness: 100, damping: 20);
      final boom = StateError('smooth-boom');
      final seen = <String>[];
      b.engine.cross(s, 0.2, (_) {
        seen.add('0.2');
        throw boom;
      });
      b.engine.cross(s, 0.4, (dir) => seen.add('0.4:${dir.name}'));

      b.clock.step(16);
      v.set(1);
      expect(() => b.clock.step(60000), throwsA(same(boom)));
      expect(seen, equals(['0.2', '0.4:forward']));
    });

    test('stops firing after unsubscribe', () {
      final b = bench();
      final v = b.engine.value(0);
      final seen = <Direction>[];
      final off = b.engine.cross(v, 0.5, seen.add);

      v.set(1);
      expect(seen, equals([Direction.forward]));
      off();
      off();
      v.set(0);
      v.set(1);
      expect(seen, equals([Direction.forward]));
    });
  });
}
