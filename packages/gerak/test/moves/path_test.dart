import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

final class _NoWorld implements World {
  const _NoWorld();
  @override
  Pose poseOf(Identified element, double time) =>
      throw StateError('along reads no other element');
}

const noWorld = _NoWorld();

Start start(Pose pose) =>
    Start(at: 0, pose: pose, speed: const {}, mode: LaneMode.replace);

Pose at<P>(Move<P> move, double t, Start from, P params) {
  final pose = move(t, from, params, noWorld);
  if (pose == null) throw StateError('the move returned null at $t');
  return pose;
}

Cubic cubic(List<double> p) =>
    Cubic(p[0], p[1], p[2], p[3], p[4], p[5], p[6], p[7]);

final sCurve = [
  cubic([0, 0, 0, 100, 100, 100, 100, 200]),
  cubic([100, 200, 100, 300, 300, 300, 300, 400]),
];

final throwsRange = throwsA(isA<RangeError>());

void main() {
  group('path', () {
    test('refuses empty, lone-move, malformed, and multi-subpath data', () {
      for (final d in [
        '',
        '   ',
        'M 5 5',
        'M 0 0 L 10 0 X',
        'L 10 0',
        'M 0 0 A 5 5 0 2 0 10 0',
        'M 0 0 L 10',
        'M 0 0 L 10 0 L 10 10 Z M 20 20 L 30 20',
        'M 3 3 A 5 5 0 0 1 3 3',
      ]) {
        expect(() => path(d), throwsRange, reason: d);
      }
      expect(() => pathOf([]), throwsRange);
    });

    test('names the problem in its message', () {
      expect(
        () => path('M 0 0 L 10 0 Z M 20 20 L 30 20'),
        throwsA(
          isA<RangeError>().having(
            (e) => e.message,
            'message',
            'path: expected a single subpath.',
          ),
        ),
      );
    });

    test('refuses cubics with non-finite coordinates', () {
      expect(
        () => pathOf([
          cubic([0, 0, double.nan, 0, 5, 0, 10, 0]),
        ]),
        throwsRange,
      );
    });

    test('reads every SVG command (absolute and relative)', () {
      const d =
          'M 0 0 L 10 0 l 10 0 H 30 h 10 V 10 v 10 '
          'C 40 25 45 30 50 30 c 5 0 10 5 10 10 '
          'S 65 50 70 50 s 5 10 10 10 '
          'Q 85 60 90 65 q 5 5 10 5 '
          'T 110 75 t 10 5 '
          'A 10 10 0 0 1 130 80 a 10 10 0 0 0 10 10 Z';
      final p = path(d);
      expect(p.length, greaterThan(100));
      final from = start({'x': 5, 'y': 7});
      expect(at(along, 0, from, AlongParams(path: p, ms: 100)), {
        'x': 5.0,
        'y': 7.0,
      });
      final end = at(along, 100, from, AlongParams(path: p, ms: 100));
      expect(end['x'], closeTo(5, 1e-6));
      expect(end['y'], closeTo(7, 1e-6));
    });

    test('reads exponents and packed numbers', () {
      final p = path('M0,0L1e1,0l-.5.5');
      expect(p.segments.length, 2);
      expect(p.segments.last.x3, closeTo(9.5, 1e-9));
      expect(p.segments.last.y3, closeTo(0.5, 1e-9));
    });

    test(
      'handles a zero-radius arc as a line and a full circle as two half arcs',
      () {
        final lineArc = path('M 0 0 A 0 4 0 0 1 9 0');
        expect(lineArc.length, closeTo(9, 1e-6));
        final end = at(
          along,
          100,
          start({'x': 0, 'y': 0}),
          AlongParams(path: lineArc, ms: 100),
        );
        expect(end['x'], closeTo(9, 1e-6));
        expect(end['y'], closeTo(0, 1e-6));

        final circle = path('M 10 0 A 10 10 0 0 1 -10 0 A 10 10 0 0 1 10 0');
        expect(circle.length, closeTo(2 * math.pi * 10, 0.05));
        final closed = at(
          along,
          100,
          start({'x': 0, 'y': 0}),
          AlongParams(path: circle, ms: 100),
        );
        expect(closed['x'], closeTo(0, 1e-5));
        expect(closed['y'], closeTo(0, 1e-5));
      },
    );
  });

  group('along', () {
    final curve = pathOf(sCurve);
    final from = start({'x': 0, 'y': 0});

    test('hits the start at 0, ends at ms, holds 1 ms, and returns null from ms + 1', () {
      final params = AlongParams(path: curve, ms: 200);
      expect(at(along, 0, from, params), {'x': 0.0, 'y': 0.0});
      expect(at(along, -50, from, params), {'x': 0.0, 'y': 0.0});
      final end = at(along, 200, from, params);
      expect(end['x'], closeTo(300, 1e-9));
      expect(end['y'], closeTo(400, 1e-9));
      expect(at(along, 200.9, from, params), end);
      expect(along(201, from, params, noWorld), isNull);
    });

    test(
      'starts at start.pose with no jump when the path does not start at 0,0',
      () {
        final offsetPath = path('M 50 80 L 150 120');
        final pose0 = start({'x': 10, 'y': 20});
        final params = AlongParams(path: offsetPath, ms: 100);
        expect(at(along, 0, pose0, params), {'x': 10.0, 'y': 20.0});
        final end = at(along, 100, pose0, params);
        expect(end['x'], closeTo(110, 1e-9));
        expect(end['y'], closeTo(60, 1e-9));
      },
    );

    test('covers equal path length in equal time steps within 2%', () {
      final params = AlongParams(path: curve, ms: 1000);
      final points = [
        for (var i = 0; i <= 10; i++) at(along, i * 100.0, from, params),
      ];
      final lengths = [
        for (var i = 1; i < points.length; i++)
          math.sqrt(
            math.pow(points[i]['x']! - points[i - 1]['x']!, 2) +
                math.pow(points[i]['y']! - points[i - 1]['y']!, 2),
          ),
      ];
      final mean = lengths.reduce((a, b) => a + b) / lengths.length;
      for (final length in lengths) {
        expect((length - mean).abs() / mean, lessThan(0.02));
      }
    });

    test('turns rotate by the heading change when rotate is true, and omits it otherwise', () {
      final quarter = path('M 0 -100 A 100 100 0 0 1 100 0');
      final pose0 = start({'x': 10, 'y': 20, 'rotate': 30});
      final turning = AlongParams(path: quarter, ms: 100, rotate: true);
      expect(at(along, 0, pose0, turning)['rotate'], closeTo(30, 1e-6));
      expect(at(along, 50, pose0, turning)['rotate'], closeTo(75, 0.05));
      expect(at(along, 100, pose0, turning)['rotate'], closeTo(120, 1e-6));
      expect(
        at(
          along,
          50,
          pose0,
          AlongParams(path: quarter, ms: 100),
        ).containsKey('rotate'),
        isFalse,
      );
    });

    test(
      'turns rotate smoothly through a whole circle, never stepping at 180',
      () {
        final circle = path('M 0 0 A 50 50 0 1 1 0 100 A 50 50 0 1 1 0 0');
        final params = AlongParams(path: circle, ms: 400, rotate: true);
        final turns = [
          for (var i = 0; i <= 400; i++)
            at(along, i.toDouble(), from, params)['rotate']!,
        ];
        for (var i = 1; i < turns.length; i++) {
          expect((turns[i] - turns[i - 1]).abs(), lessThan(5));
        }
        expect(turns.last.abs(), closeTo(360, 0.5));
      },
    );

    test('turns by the corner\'s own angle at a short segment, never the long way round', () {
      final hook = path('M 0 0 L 101 0 L 101 0.5 L 1 -1.25');
      final params = AlongParams(path: hook, ms: 2000, rotate: true);
      final turns = [
        for (var i = 0; i <= 2000; i++)
          at(along, i.toDouble(), from, params)['rotate']!,
      ];
      for (var i = 1; i < turns.length; i++) {
        expect((turns[i] - turns[i - 1]).abs(), lessThan(92));
      }
      expect(turns.last, closeTo(181, 0.5));
    });

    test('applies a custom ease to the path share', () {
      final straight = path('M 0 0 L 100 0');
      final mid = at(
        along,
        50,
        from,
        AlongParams(path: straight, ms: 100, ease: Eases.quadIn),
      );
      expect(mid['x'], closeTo(25, 1e-6));
    });

    test('refuses invalid ms', () {
      for (final ms in [0.0, -10.0, double.nan]) {
        expect(
          () => along(0, from, AlongParams(path: curve, ms: ms), noWorld),
          throwsRange,
        );
      }
    });

    test('runs on an engine element', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<Object>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      final node = Object();
      final el = engine.element(node, {'x': 0, 'y': 0});
      el.run(along, AlongParams(path: path('M 0 0 L 40 30'), ms: 100));
      clock.step(50);
      final mid = writer.writes.where((w) => identical(w.node, node)).last.pose;
      expect(mid['x'], closeTo(20, 1e-6));
      expect(mid['y'], closeTo(15, 1e-6));
    });
  });
}
