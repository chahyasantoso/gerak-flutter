import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

/// One coordinate of a cubic Bézier with P0 = 0 and P3 = 1, in Bernstein form.
double bezier(double p1, double p2, double t) {
  final s = 1 - t;
  return 3 * s * s * t * p1 + 3 * s * t * t * p2 + t * t * t;
}

/// Reference: bisect t so x(t) = u over [0, 1] for 100 steps, then return y(t); 0 at 0 and 1 at 1 as CSS does.
Ease reference(double x1, double y1, double x2, double y2) {
  return (u) {
    if (u <= 0) return 0;
    if (u >= 1) return 1;
    double lo = 0;
    double hi = 1;
    for (var i = 0; i < 100; i++) {
      final mid = (lo + hi) / 2;
      if (bezier(x1, x2, mid) < u) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return bezier(y1, y2, (lo + hi) / 2);
  };
}

const xs = <double>[0, 0.1, 0.25, 0.42, 0.58, 0.75, 0.9, 1.0];
const ys = <double>[-0.6, 0, 0.1, 0.5, 1, 1.6];

final class _NoWorld implements World {
  const _NoWorld();
  @override
  Pose poseOf(Identified element, double time) =>
      throw StateError('easeTo reads no other element');
}

void main() {
  group('E65: cubicBezier matches CSS cubic-bezier()', () {
    test('matches the reference within 1e-4 over a grid of control points', () {
      var index = 0;
      var curves = 0;
      double worst = 0;
      for (final x1 in xs) {
        for (final x2 in xs) {
          for (final y1 in ys) {
            for (final y2 in ys) {
              index += 1;
              if (index % 4 != 0) continue;
              curves += 1;
              final curve = cubicBezier(x1, y1, x2, y2);
              final ref = reference(x1, y1, x2, y2);
              for (var k = 0; k <= 100; k++) {
                final u = k / 100;
                worst = math.max(worst, (curve(u) - ref(u)).abs());
              }
            }
          }
        }
      }
      expect(curves, greaterThanOrEqualTo(300));
      expect(worst, lessThan(1e-4));
    });

    test('matches the CSS ease and linear keywords', () {
      final ease = cubicBezier(0.25, 0.1, 0.25, 1);
      expect(ease(0.5), closeTo(0.8024033877399112, 5e-5));
      final linear = cubicBezier(0, 0, 1, 1);
      for (var k = 0; k <= 100; k++) {
        expect(linear(k / 100), closeTo(k / 100, 5e-10));
      }
    });

    test('is 0 at 0 and 1 at 1', () {
      final curve = cubicBezier(0.42, 1.6, 0.58, -0.6);
      expect(curve(0), equals(0));
      expect(curve(1), equals(1));
      expect(curve(-1), equals(0));
      expect(curve(2), equals(1));
    });

    test('throws a RangeError for x outside [0, 1] or not a number', () {
      expect(() => cubicBezier(-0.1, 0, 1, 1), throwsRangeError);
      expect(() => cubicBezier(0, 0, 1.2, 1), throwsRangeError);
      expect(() => cubicBezier(double.nan, 0, 0.5, 1), throwsRangeError);
      expect(() => cubicBezier(0.2, double.nan, 0.2, 1), throwsRangeError);
    });

    test("works as easeTo's ease", () {
      final curve = cubicBezier(0.42, 0, 0.58, 1.6);
      const from = Start(
        at: 0,
        pose: {'x': 0},
        speed: {},
        mode: LaneMode.replace,
      );
      final pose = easeTo(
        200,
        from,
        EaseToParams(to: {'x': 80}, ms: 400, ease: curve),
        const _NoWorld(),
      );
      expect(
        pose?['x'],
        closeTo(80 * reference(0.42, 0, 0.58, 1.6)(0.5), 5e-5),
      );
    });
  });
}
