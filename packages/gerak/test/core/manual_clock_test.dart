import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

void main() {
  group('the manual clock', () {
    test(
      'runs a scheduled tick once, when the clock next moves, at the new time',
      () {
        final clock = ManualClock(5);
        final seen = <double>[];
        clock.schedule(() => seen.add(clock.now()));

        expect(clock.pending(), isTrue);
        clock.step(10);
        clock.to(40);

        expect(seen, equals([15]));
        expect(clock.pending(), isFalse);
      },
    );

    test('runs a tick scheduled during a tick at the following move', () {
      final clock = ManualClock();
      final seen = <double>[];
      late void Function() tick;
      tick = () {
        seen.add(clock.now());
        clock.schedule(tick);
      };
      clock.schedule(tick);
      clock.to(10);
      clock.to(20);

      expect(seen, equals([10, 20]));
      expect(clock.pending(), isTrue);
    });

    test('runs the same tick once however often it was scheduled', () {
      final clock = ManualClock();
      var runs = 0;
      void tick() {
        runs += 1;
      }

      clock.schedule(tick);
      clock.schedule(tick);
      clock.step(1);

      expect(runs, equals(1));
    });

    test('moves without a tick on set, leaving the tick for the next move', () {
      final clock = ManualClock();
      final seen = <double>[];
      clock.schedule(() => seen.add(clock.now()));
      clock.set(7);

      expect(seen, isEmpty);
      expect(clock.pending(), isTrue);
      clock.to(16);
      expect(seen, equals([16]));
    });

    test('never moves back', () {
      final clock = ManualClock(10);

      expect(() => clock.to(9), throwsRangeError);
      expect(clock.now(), equals(10));
    });
  });
}
