import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

final class _NoWorld implements World {
  const _NoWorld();
  @override
  Pose poseOf(Identified element, double time) =>
      throw StateError('keyframes reads no other element');
}

const noWorld = _NoWorld();

Start start(Pose pose, [Pose speed = const {}]) =>
    Start(at: 0, pose: pose, speed: speed, mode: LaneMode.replace);

Pose at<P>(Move<P> move, double t, Start from, P params) {
  final pose = move(t, from, params, noWorld);
  if (pose == null) throw StateError('the move returned null at $t');
  return pose;
}

KeyframesParams kp(List<Keyframe> stops, {SmoothEnd? smooth}) =>
    KeyframesParams(stops: stops, smooth: smooth);

Keyframe k(double at, Pose to, [Ease? ease]) =>
    Keyframe(at: at, to: to, ease: ease);

/// Reference monotone cubic from kite-reel's `curveEase` (`end: "moving"`).
double Function(double) referenceCurveEase(List<(double, double)> pts) {
  final n = pts.length;
  final xs = [for (final p in pts) p.$1];
  final ys = [for (final p in pts) p.$2];
  final d = <double>[];
  final m = <double>[];
  for (var i = 0; i < n - 1; i++) {
    d.add((ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i]));
  }
  for (var i = 0; i < n; i++) {
    if (i == 0 || i == n - 1) {
      m.add(i != 0 ? d[n - 2] : 0);
      continue;
    }
    final h0 = xs[i] - xs[i - 1];
    final h1 = xs[i + 1] - xs[i];
    final w1 = 2 * h1 + h0;
    final w2 = h1 + 2 * h0;
    m.add(d[i - 1] * d[i] <= 0 ? 0 : (w1 + w2) / (w1 / d[i - 1] + w2 / d[i]));
  }
  double f(double s) {
    var i = 0;
    while (i < n - 2 && s > xs[i + 1]) {
      i++;
    }
    final h = xs[i + 1] - xs[i];
    final u = math.max(0.0, math.min(1.0, (s - xs[i]) / h));
    final u2 = u * u;
    final u3 = u2 * u;
    return (2 * u3 - 3 * u2 + 1) * ys[i] +
        (u3 - 2 * u2 + u) * h * m[i] +
        (-2 * u3 + 3 * u2) * ys[i + 1] +
        (u3 - u2) * h * m[i + 1];
  }

  return (u) =>
      (f(xs[0] + u * (xs[n - 1] - xs[0])) - ys[0]) / (ys[n - 1] - ys[0]);
}

double log2(double x) => math.log(x) / math.ln2;

void main() {
  group('keyframes', () {
    test(
      "reaches each stop's `to` at its `at` and eases linearly by default",
      () {
        final from = start({'x': 0, 'y': 10});
        final params = kp([
          k(100, {'x': 100, 'y': 30}),
          k(300, {'x': 200, 'y': 10}),
        ]);

        expect(at(keyframes, 0, from, params), equals({'x': 0.0, 'y': 10.0}));
        expect(at(keyframes, 50, from, params), equals({'x': 50.0, 'y': 20.0}));
        expect(
          at(keyframes, 100, from, params),
          equals({'x': 100.0, 'y': 30.0}),
        );
        expect(
          at(keyframes, 200, from, params),
          equals({'x': 150.0, 'y': 20.0}),
        );
        expect(
          at(keyframes, 300, from, params),
          equals({'x': 200.0, 'y': 10.0}),
        );
      },
    );

    test("eases between stops with each stop's ease", () {
      final from = start({'x': 0});
      final params = kp([
        k(100, {'x': 100}, Eases.quadIn),
        k(200, {'x': 200}, Eases.cubicOut),
      ]);

      expect(
        at(keyframes, 50, from, params)['x'],
        closeTo(100 * Eases.quadIn(0.5), 5e-10),
      );
      expect(
        at(keyframes, 150, from, params)['x'],
        closeTo(100 + 100 * Eases.cubicOut(0.5), 5e-10),
      );
    });

    test('holds a property that a stop leaves out', () {
      final from = start({'x': 0, 'y': 0});
      final params = kp([
        k(100, {'x': 100, 'y': 40}),
        k(200, {'x': 200}),
        k(300, {'x': 300, 'y': 140}),
      ]);

      expect(at(keyframes, 150, from, params), equals({'x': 150.0, 'y': 40.0}));
      expect(at(keyframes, 200, from, params), equals({'x': 200.0, 'y': 40.0}));
      expect(at(keyframes, 250, from, params), equals({'x': 250.0, 'y': 90.0}));
      expect(
        at(keyframes, 300, from, params),
        equals({'x': 300.0, 'y': 140.0}),
      );
    });

    test('starts a property absent from start.pose from its identity', () {
      final from = start({'x': 0});
      final params = kp([
        k(100, {'x': 50}),
        k(200, {'x': 100, 'opacity': 0.4, 'y': 20}),
        k(300, {'opacity': 1}),
      ]);

      expect(
        at(keyframes, 0, from, params),
        equals({'x': 0.0, 'opacity': 1.0, 'y': 0.0}),
      );
      expect(
        at(keyframes, 150, from, params),
        equals({'x': 75.0, 'opacity': 0.7, 'y': 10.0}),
      );
      expect(
        at(keyframes, 250, from, params),
        equals({'x': 100.0, 'opacity': 0.7, 'y': 20.0}),
      );
      expect(
        at(keyframes, 300, from, params),
        equals({'x': 100.0, 'opacity': 1.0, 'y': 20.0}),
      );
    });

    test('holds the last values until last.at + 1, then returns null', () {
      final from = start({'x': 0, 'y': 0});
      final params = kp([
        k(100, {'x': 10, 'y': 20}),
        k(200, {'x': 50}),
      ]);

      expect(at(keyframes, 200, from, params), equals({'x': 50.0, 'y': 20.0}));
      expect(
        at(keyframes, 200.9, from, params),
        equals({'x': 50.0, 'y': 20.0}),
      );
      expect(keyframes(201, from, params, noWorld), isNull);
      expect(keyframes(500, from, params, noWorld), isNull);
    });

    test('handles equal consecutive `at` values as a step without dividing by zero', () {
      final from = start({'x': 0});
      final params = kp([
        k(100, {'x': 50}),
        k(100, {'x': 200}),
        k(200, {'x': 300}),
      ]);

      expect(at(keyframes, 50, from, params), equals({'x': 25.0}));
      expect(at(keyframes, 100, from, params), equals({'x': 200.0}));
      expect(at(keyframes, 150, from, params), equals({'x': 250.0}));
    });

    test('handles a first stop at 0', () {
      final from = start({'x': 0});
      final params = kp([
        k(0, {'x': 40}),
        k(100, {'x': 140}),
      ]);

      expect(at(keyframes, 0, from, params), equals({'x': 40.0}));
      expect(at(keyframes, 50, from, params), equals({'x': 90.0}));
      expect(at(keyframes, 100, from, params), equals({'x': 140.0}));
    });

    test('refuses bad stops with a RangeError on the first call', () {
      final from = start({'x': 0});

      expect(() => keyframes(0, from, kp([]), noWorld), throwsRangeError);
      expect(
        () => keyframes(
          0,
          from,
          kp([
            k(-1, {'x': 1}),
          ]),
          noWorld,
        ),
        throwsRangeError,
      );
      expect(
        () => keyframes(
          0,
          from,
          kp([
            k(double.nan, {'x': 1}),
          ]),
          noWorld,
        ),
        throwsRangeError,
      );
      expect(
        () => keyframes(
          0,
          from,
          kp([
            k(double.infinity, {'x': 1}),
          ]),
          noWorld,
        ),
        throwsRangeError,
      );
      expect(
        () => keyframes(
          0,
          from,
          kp([
            k(100, {'x': 1}),
            k(50, {'x': 2}),
          ]),
          noWorld,
        ),
        throwsRangeError,
      );
      expect(
        () => keyframes(
          0,
          from,
          kp([
            k(100, {'x': double.nan}),
          ]),
          noWorld,
        ),
        throwsRangeError,
      );
      expect(
        () => keyframes(
          0,
          from,
          kp([
            k(100, {'x': double.infinity}),
          ]),
          noWorld,
        ),
        throwsRangeError,
      );
    });
  });

  group('E75: keyframes with smooth', () {
    test('is C1 at every inner stop for 4+ unevenly spaced stops', () {
      final from = start({'x': 0});
      final params = kp([
        k(120, {'x': 40}),
        k(200, {'x': 150}),
        k(550, {'x': 260}),
        k(700, {'x': 400}),
      ], smooth: SmoothEnd.rest);
      const dt = 1e-4;
      for (final inner in [120.0, 200.0, 550.0]) {
        final left =
            (at(keyframes, inner, from, params)['x']! -
                at(keyframes, inner - dt, from, params)['x']!) /
            dt;
        final right =
            (at(keyframes, inner + dt, from, params)['x']! -
                at(keyframes, inner, from, params)['x']!) /
            dt;
        expect((left - right).abs(), lessThan(1e-3));
        expect(left, greaterThan(0));
      }
    });

    test('never leaves [min, max] of the two stops either side of each span, including non-monotone sequences', () {
      final from = start({'x': 10});
      final stops = [
        k(100, {'x': 120}),
        k(220, {'x': 30}),
        k(400, {'x': 200}),
        k(500, {'x': 200}),
        k(650, {'x': 50}),
      ];
      final params = kp(stops, smooth: SmoothEnd.rest);
      final knots = [
        (at: 0.0, x: 10.0),
        for (final s in stops) (at: s.at, x: s.to['x']!),
      ];
      for (var i = 0; i < knots.length - 1; i++) {
        final a = knots[i];
        final b = knots[i + 1];
        final lo = math.min(a.x, b.x) - 1e-9;
        final hi = math.max(a.x, b.x) + 1e-9;
        for (var step = 0; step <= 100; step++) {
          final t = a.at + ((b.at - a.at) * step) / 100;
          final val = at(keyframes, t, from, params)['x']!;
          expect(val, greaterThanOrEqualTo(lo));
          expect(val, lessThanOrEqualTo(hi));
        }
      }
    });

    test('starts at rest, ends at rest for smooth: true, and ends at last secant slope for end: moving', () {
      final from = start({'x': 0});
      final stops = [
        k(100, {'x': 50}),
        k(300, {'x': 250}),
      ];
      const dt = 1e-4;

      final restParams = kp(stops, smooth: SmoothEnd.rest);
      final startSlopeRest =
          (at(keyframes, dt, from, restParams)['x']! -
              at(keyframes, 0, from, restParams)['x']!) /
          dt;
      final endSlopeRest =
          (at(keyframes, 300, from, restParams)['x']! -
              at(keyframes, 300 - dt, from, restParams)['x']!) /
          dt;
      expect(startSlopeRest.abs(), lessThan(1e-3));
      expect(endSlopeRest.abs(), lessThan(1e-3));

      final movingParams = kp(stops, smooth: SmoothEnd.moving);
      final startSlopeMoving =
          (at(keyframes, dt, from, movingParams)['x']! -
              at(keyframes, 0, from, movingParams)['x']!) /
          dt;
      final endSlopeMoving =
          (at(keyframes, 300, from, movingParams)['x']! -
              at(keyframes, 300 - dt, from, movingParams)['x']!) /
          dt;
      const lastSecant = (250 - 50) / (300 - 100);
      expect(startSlopeMoving.abs(), lessThan(1e-3));
      expect(endSlopeMoving, closeTo(lastSecant, 5e-4));
    });

    test('gives a key omitted from a middle stop no knot there', () {
      final from = start({'x': 0, 'y': 0});
      final combined = kp([
        k(100, {'x': 50}),
        k(200, {'x': 150, 'y': 100}),
        k(300, {'x': 200}),
        k(400, {'x': 300, 'y': 200}),
      ], smooth: SmoothEnd.rest);
      final yOnly = kp([
        k(200, {'y': 100}),
        k(400, {'y': 200}),
      ], smooth: SmoothEnd.rest);
      for (var t = 0.0; t <= 400; t += 20) {
        expect(
          at(keyframes, t, from, combined)['y'],
          closeTo(at(keyframes, t, from, yOnly)['y']!, 5e-13),
        );
      }
    });

    test(
      'matches the kite reel curveEase reference within 1e-9 at every 1/60 s',
      () {
        final pts = <(double, double)>[
          (20, log2(1.5)),
          (23.5, log2(3.3)),
          (25, log2(9.6)),
          (26, log2(11)),
          (26.5, log2(30)),
        ];
        final ref = referenceCurveEase(pts);
        final y0 = pts[0].$2;
        final yEnd = pts[pts.length - 1].$2;
        final from = start({'lz': y0});
        final params = kp([
          for (final (s, v) in pts.skip(1)) k((s - 20) * 1000, {'lz': v}),
        ], smooth: SmoothEnd.moving);
        const totalMs = 6500.0;
        final frameCount = ((totalMs / 1000) * 60).round();
        for (var f = 0; f <= frameCount; f++) {
          final t = (f * 1000) / 60;
          final u = t / totalMs;
          final expected = y0 + ref(u) * (yEnd - y0);
          expect(
            at(keyframes, t, from, params)['lz'],
            closeTo(expected, 5e-10),
          );
        }
      },
    );

    test('throws RangeError with keyframes: prefix for stop.ease or duplicate at for same key', () {
      final from = start({'x': 0});
      final prefixed = throwsA(
        isA<RangeError>().having(
          (e) => e.message.toString(),
          'message',
          startsWith('keyframes:'),
        ),
      );
      expect(
        () => keyframes(
          0,
          from,
          kp([
            k(100, {'x': 10}, Eases.quadIn),
          ], smooth: SmoothEnd.rest),
          noWorld,
        ),
        prefixed,
      );
      expect(
        () => keyframes(
          0,
          from,
          kp([
            k(100, {'x': 10}),
            k(100, {'x': 20}),
          ], smooth: SmoothEnd.rest),
          noWorld,
        ),
        prefixed,
      );
      expect(
        () => keyframes(
          0,
          from,
          kp([
            k(0, {'x': 10}),
            k(0, {'x': 20}),
          ], smooth: SmoothEnd.rest),
          noWorld,
        ),
        prefixed,
      );
    });
  });
}
