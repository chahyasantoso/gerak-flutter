import 'package:gerak/moves.dart';
import 'package:test/test.dart';

void main() {
  group('rubberBand', () {
    group('within bounds', () {
      test(
        'returns input unchanged inside [min, max] including exact edges',
        () {
          expect(rubberBand(0, min: 0, max: 100, give: 50), equals(0));
          expect(rubberBand(42.5, min: 0, max: 100, give: 50), equals(42.5));
          expect(rubberBand(100, min: 0, max: 100, give: 50), equals(100));
          expect(rubberBand(-10, min: -20, max: -5, give: 30), equals(-10));
        },
      );

      test('handles min == max cleanly at the single rest point', () {
        expect(rubberBand(25, min: 25, max: 25, give: 40), equals(25));
      });
    });

    group('overshoot curve', () {
      test('matches exact iOS resistance formula past min and max', () {
        const min = 10.0;
        const max = 110.0;
        const give = 80.0;

        for (final d in [1.0, 10.0, 50.0, 200.0, 1000.0]) {
          final expectedDelta = (1 - 1 / (d * 0.55 / give + 1)) * give;

          expect(
            rubberBand(min - d, min: min, max: max, give: give),
            closeTo(min - expectedDelta, 1e-12),
          );
          expect(
            rubberBand(max + d, min: min, max: max, give: give),
            closeTo(max + expectedDelta, 1e-12),
          );
        }
      });

      test('is continuous at both edges', () {
        const min = -40.0;
        const max = 60.0;
        const give = 100.0;

        expect(
          rubberBand(min - 1e-9, min: min, max: max, give: give),
          closeTo(min, 1e-8),
        );
        expect(
          rubberBand(max + 1e-9, min: min, max: max, give: give),
          closeTo(max, 1e-8),
        );
      });

      test('is symmetric beyond min and max', () {
        const min = -30.0;
        const max = 70.0;
        const give = 60.0;

        for (final d in [0.5, 12.0, 60.0, 400.0]) {
          final belowOffset =
              min - rubberBand(min - d, min: min, max: max, give: give);
          final aboveOffset =
              rubberBand(max + d, min: min, max: max, give: give) - max;
          expect(belowOffset, closeTo(aboveOffset, 1e-12));
        }
      });

      test('applies elastic resistance symmetrically when min == max', () {
        const anchor = 50.0;
        const give = 40.0;
        const d = 25.0;
        const expectedDelta = (1 - 1 / (d * 0.55 / give + 1)) * give;

        expect(
          rubberBand(anchor - d, min: anchor, max: anchor, give: give),
          closeTo(anchor - expectedDelta, 1e-12),
        );
        expect(
          rubberBand(anchor + d, min: anchor, max: anchor, give: give),
          closeTo(anchor + expectedDelta, 1e-12),
        );
      });

      test(
        'stays strictly within asymptotic bounds (min - give, max + give)',
        () {
          const min = 0.0;
          const max = 200.0;
          const give = 120.0;

          for (final d in [1.0, 100.0, 1e4, 1e8]) {
            final low = rubberBand(min - d, min: min, max: max, give: give);
            final high = rubberBand(max + d, min: min, max: max, give: give);
            expect(low, greaterThan(min - give));
            expect(low, lessThan(min));
            expect(high, lessThan(max + give));
            expect(high, greaterThan(max));
          }

          expect(
            rubberBand(max + 1e7, min: min, max: max, give: give),
            closeTo(max + give, 1e-2),
          );
          expect(
            rubberBand(min - 1e7, min: min, max: max, give: give),
            closeTo(min - give, 1e-2),
          );
        },
      );

      test('is strictly monotonic across the full domain', () {
        const min = 0.0;
        const max = 100.0;
        const give = 75.0;

        var previous = rubberBand(-1000, min: min, max: max, give: give);
        for (var x = -950.0; x <= 1100.0; x += 25.0) {
          final current = rubberBand(x, min: min, max: max, give: give);
          expect(current, greaterThan(previous), reason: 'at x=$x');
          previous = current;
        }
      });
    });

    group('validation', () {
      test('throws $RangeError on non-finite n, min, max, or give', () {
        for (final bad in [
          double.nan,
          double.infinity,
          double.negativeInfinity,
        ]) {
          expect(
            () => rubberBand(bad, min: 0, max: 100, give: 50),
            throwsRangeError,
          );
          expect(
            () => rubberBand(50, min: bad, max: 100, give: 50),
            throwsRangeError,
          );
          expect(
            () => rubberBand(50, min: 0, max: bad, give: 50),
            throwsRangeError,
          );
          expect(
            () => rubberBand(50, min: 0, max: 100, give: bad),
            throwsRangeError,
          );
        }
      });

      test('throws $RangeError when min > max or give <= 0', () {
        expect(
          () => rubberBand(50, min: 100, max: 10, give: 50),
          throwsRangeError,
        );
        expect(
          () => rubberBand(50, min: 0, max: 100, give: 0),
          throwsRangeError,
        );
        expect(
          () => rubberBand(50, min: 0, max: 100, give: -10),
          throwsRangeError,
        );
      });
    });
  });

  group('unband', () {
    test('gives back the pull that rubberBand shows', () {
      for (final pull in [
        -300.0,
        -20.0,
        -0.1,
        0.0,
        42.5,
        100.0,
        101.0,
        400.0,
      ]) {
        final shown = rubberBand(pull, min: 0, max: 100, give: 80);
        expect(
          unband(shown, min: 0, max: 100, give: 80),
          closeTo(pull, 1e-6),
          reason: 'pulled to $pull',
        );
      }
    });

    test('stays finite at and past a stretch no pull reaches', () {
      final most = unband(180, min: 0, max: 100, give: 80);
      expect(most.isFinite, isTrue);
      expect(unband(500, min: 0, max: 100, give: 80), most);
      expect(
        unband(-400, min: 0, max: 100, give: 80),
        closeTo(100 - most, 1e-6),
      );
      expect(rubberBand(most, min: 0, max: 100, give: 80), closeTo(176, 1e-6));
    });

    test('throws $RangeError as rubberBand does', () {
      expect(
        () => unband(double.nan, min: 0, max: 1, give: 1),
        throwsRangeError,
      );
      expect(() => unband(0, min: 2, max: 1, give: 1), throwsRangeError);
      expect(() => unband(0, min: 0, max: 1, give: 0), throwsRangeError);
    });
  });
}
