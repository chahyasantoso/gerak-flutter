import 'dart:math' as math;

import 'package:gerak/moves.dart';
import 'package:test/test.dart';

final samples = [for (var i = 0; i < 51; i++) i / 50];

double maxOf(Iterable<double> values) => values.reduce(math.max);
double minOf(Iterable<double> values) => values.reduce(math.min);

void main() {
  group('spring', () {
    test(
      'springMemory is when a kick has shrunk below its rest, rung or not',
      () {
        for (final options in const [
          SpringOptions(stiffness: 170, damping: 8),
          SpringOptions(stiffness: 220, damping: 30),
          SpringOptions(stiffness: 100, damping: 40),
        ]) {
          const rest = 1e-4;
          final seconds = springMemory(options, rest);
          expect(seconds, greaterThan(0));
          // From then on, a kick of speed 1 never strays past rest again.
          for (var i = 0; i < 50; i++) {
            final s = spring(0, 1, seconds + i / 20, options);
            expect(
              s.offset.abs(),
              lessThan(rest),
              reason: '$options at +${i / 20}s',
            );
          }
        }
        expect(
          springMemory(const SpringOptions(stiffness: 100, damping: 0), 1e-4),
          double.infinity,
        );
      },
    );
    test(
      'rings under-damped, creeps critical and over-damped, and comes to rest',
      () {
        final under = [
          for (var i = 0; i < 200; i++)
            spring(
              -1,
              0,
              i / 100,
              const SpringOptions(stiffness: 170, damping: 8),
            ),
        ];
        expect(maxOf(under.map((s) => s.offset)), greaterThan(0.1));
        for (final damping in [2 * math.sqrt(170), 60.0]) {
          final offsets = [
            for (final u in samples)
              spring(
                -1,
                0,
                u * 2,
                SpringOptions(stiffness: 170, damping: damping),
              ).offset,
          ];
          expect(maxOf(offsets), lessThanOrEqualTo(0));
          expect(offsets.last, closeTo(0, 5e-3));
        }
      },
    );

    test('starts where it is told, at the speed it is told', () {
      final start = spring(
        3,
        -5,
        0,
        const SpringOptions(stiffness: 100, damping: 10),
      );
      expect(start.offset, closeTo(3, 5e-13));
      expect(start.speed, closeTo(-5, 5e-13));
    });

    test('refuses a spring with no stiffness or a negative damping', () {
      expect(
        () => spring(1, 0, 1, const SpringOptions(stiffness: 0, damping: 1)),
        throwsRangeError,
      );
      expect(
        () => spring(1, 0, 1, const SpringOptions(stiffness: 1, damping: -1)),
        throwsRangeError,
      );
    });
  });

  group('springEase', () {
    test('is exactly 0 at the start and 1 at the end', () {
      for (final damping in [6.0, 14.0, 26.0, 60.0]) {
        final curve = springEase(
          SpringOptions(stiffness: 170, damping: damping),
        );
        expect(curve(0), equals(0));
        expect(curve(1), equals(1));
      }
    });

    test('overshoots only when under-damped, more as damping drops', () {
      double peak(double damping) => maxOf(
        samples.map(
          springEase(SpringOptions(stiffness: 170, damping: damping)),
        ),
      );
      expect(peak(26), lessThanOrEqualTo(1));
      expect(peak(14), greaterThan(1));
      expect(peak(6), greaterThan(peak(14)));
    });

    test('never turns back when over-damped', () {
      final curve = springEase(
        const SpringOptions(stiffness: 170, damping: 60),
      );
      final values = samples.map(curve).toList();
      for (var i = 1; i < values.length; i += 1) {
        expect(values[i], greaterThanOrEqualTo(values[i - 1]));
      }
    });

    test('keeps its shape under extreme damping, where a subtraction would cancel to 0', () {
      final heavy = springEase(const SpringOptions(stiffness: 1, damping: 1e9));
      expect(heavy(0.5), greaterThan(0));
      expect(heavy(1), equals(1));
      final a = springEase(const SpringOptions(stiffness: 100, damping: 1e8))(
        0.5,
      );
      final b = springEase(const SpringOptions(stiffness: 100, damping: 1e9))(
        0.5,
      );
      expect(a, closeTo(b, 5e-4));
    });

    test('refuses a spring that never settles', () {
      expect(
        () => springEase(const SpringOptions(stiffness: 170, damping: 0)),
        throwsRangeError,
      );
    });
  });

  group('backEase', () {
    const s = 1.70158;
    double oldIn(double u) => u * u * ((s + 1) * u - s);
    double oldOut(double u) => 1 - oldIn(1 - u);
    double oldInOut(double u) =>
        u < 0.5 ? oldIn(2 * u) / 2 : 1 - oldIn(2 - 2 * u) / 2;

    test('keeps the named back eases at their values', () {
      for (final u in samples) {
        expect(Eases.backIn(u), equals(oldIn(u)));
        expect(Eases.backOut(u), equals(oldOut(u)));
        expect(Eases.backInOut(u), equals(oldInOut(u)));
      }
    });

    test(
      'dips further before it goes as the amount grows, and is the cubic at 0',
      () {
        double dip(double amount) => minOf(
          samples.map(
            backEase(amount: amount, direction: EaseDirection.inward),
          ),
        );
        expect(dip(3), lessThan(dip(1)));
        for (final u in samples) {
          expect(
            backEase(amount: 0, direction: EaseDirection.inward)(u),
            closeTo(math.pow(u, 3), 5e-13),
          );
        }
      },
    );

    test('refuses a negative amount', () {
      expect(
        () => backEase(amount: -1, direction: EaseDirection.outward),
        throwsRangeError,
      );
    });
  });

  group('ease', () {
    test('starts every curve at 0 and ends it at 1', () {
      // Dart has no Object.entries over a class's statics; every Eases member is listed here.
      final curves = <String, Ease>{
        'linear': Eases.linear,
        'sineIn': Eases.sineIn,
        'sineOut': Eases.sineOut,
        'sineInOut': Eases.sineInOut,
        'quadIn': Eases.quadIn,
        'quadOut': Eases.quadOut,
        'quadInOut': Eases.quadInOut,
        'cubicIn': Eases.cubicIn,
        'cubicOut': Eases.cubicOut,
        'cubicInOut': Eases.cubicInOut,
        'quartIn': Eases.quartIn,
        'quartOut': Eases.quartOut,
        'quartInOut': Eases.quartInOut,
        'expoIn': Eases.expoIn,
        'expoOut': Eases.expoOut,
        'expoInOut': Eases.expoInOut,
        'backIn': Eases.backIn,
        'backOut': Eases.backOut,
        'backInOut': Eases.backInOut,
        'elasticOut': Eases.elasticOut,
        'bounceOut': Eases.bounceOut,
        'bounceIn': Eases.bounceIn,
      };
      for (final MapEntry(key: name, value: curve) in curves.entries) {
        expect(curve(0), closeTo(0, 5e-10), reason: name);
        expect(curve(1), closeTo(1, 5e-10), reason: name);
      }
    });

    test('every built-in ease is a compile-time constant', () {
      const curves = <Ease>[
        Eases.linear,
        Eases.sineIn,
        Eases.sineOut,
        Eases.sineInOut,
        Eases.quadIn,
        Eases.quadOut,
        Eases.quadInOut,
        Eases.cubicIn,
        Eases.cubicOut,
        Eases.cubicInOut,
        Eases.quartIn,
        Eases.quartOut,
        Eases.quartInOut,
        Eases.expoIn,
        Eases.expoOut,
        Eases.expoInOut,
        Eases.backIn,
        Eases.backOut,
        Eases.backInOut,
        Eases.elasticOut,
        Eases.bounceOut,
        Eases.bounceIn,
      ];
      const stops = [
        Keyframe(at: 100, to: {'x': 1}, ease: Eases.cubicOut),
        Keyframe(at: 200, to: {'x': 0}, ease: Eases.quadInOut),
      ];
      const params = EaseToParams(to: {'x': 1}, ms: 100, ease: Eases.sineOut);
      expect(curves, hasLength(22));
      expect(stops, hasLength(2));
      expect(params.ease, same(Eases.sineOut));
    });
  });

  group('mix', () {
    test('blends numbers', () {
      expect(mix(10, 20, 0.25), equals(12.5));
    });
  });

  group('seeded', () {
    test(
      'repeats for a seed, differs between seeds, and stays from 0 up to 1',
      () {
        List<double> draw(double seed) {
          final next = seeded(seed);
          return [for (var i = 0; i < 50; i++) next()];
        }

        expect(draw(7), equals(draw(7)));
        expect(draw(7), isNot(equals(draw(8))));
        for (final value in draw(3)) {
          expect(value >= 0 && value < 1, isTrue);
        }
      },
    );
  });

  group('clamp', () {
    test('holds a value in its range and passes NaN through', () {
      expect([
        clamp(5, 0, 1),
        clamp(-5, 0, 1),
        clamp(0.5, 0, 1),
      ], equals([1, 0, 0.5]));
      expect(clamp(double.nan, 0, 1).isNaN, isTrue);
    });
  });
}
