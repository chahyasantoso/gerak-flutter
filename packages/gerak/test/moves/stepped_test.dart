import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

final class _NoWorld implements World {
  const _NoWorld();
  @override
  Pose poseOf(Identified element, double time) =>
      throw StateError('stepped reads no other element');
}

const noWorld = _NoWorld();

final class LinearParams {
  final double rate;
  final double? end;
  const LinearParams(this.rate, {this.end});
}

final linearX = Move<LinearParams>((t, start, params, _) {
  final end = params.end;
  if (end != null && t > end) return null;
  return {'x': (start.pose['x'] ?? 0) + t * params.rate};
});

Matcher throwsSteppedError() => throwsA(
  isA<RangeError>().having(
    (e) => e.message.toString(),
    'message',
    startsWith('stepped:'),
  ),
);

void main() {
  group('E76: stepped', () {
    test(
      'evaluates the inner move at the grid time at or below start.at + t',
      () {
        final move = stepped(linearX, fps: 8);
        const start = Start(
          at: 50,
          pose: {'x': 10},
          speed: {},
          mode: LaneMode.replace,
        );
        // At 8 fps, grid ticks are 0, 125, 250, 375, ...
        // start.at + t = 50 + 100 = 150 -> grid time 125 -> inner t = 75
        expect(
          move(100, start, const LinearParams(2), noWorld),
          equals({'x': 10.0 + 75 * 2}),
        );
        // start.at + t = 50 + 50 = 100 -> grid time 0 -> inner t = max(0, -50) = 0
        expect(
          move(50, start, const LinearParams(2), noWorld),
          equals({'x': 10.0}),
        );
        // returns null when inner move returns null
        expect(
          move(300, start, const LinearParams(1, end: 150), noWorld),
          isNull,
        );
      },
    );

    test('steps two runs with different start.at on the same global ticks', () {
      final move = stepped(linearX, fps: 8);
      const a = Start(at: 0, pose: {'x': 0}, speed: {}, mode: LaneMode.replace);
      const b = Start(
        at: 40,
        pose: {'x': 0},
        speed: {},
        mode: LaneMode.replace,
      );
      final changedA = <int>[];
      final changedB = <int>[];
      double? prevA;
      double? prevB;

      for (var tick = 0; tick <= 60; tick++) {
        final time = (tick * 1000) / 60;
        if (time >= 40) {
          final va = move(time - a.at, a, const LinearParams(1), noWorld)?['x'];
          final vb = move(time - b.at, b, const LinearParams(1), noWorld)?['x'];
          if (prevA != null && va != prevA) changedA.add(tick);
          if (prevB != null && vb != prevB) changedB.add(tick);
          prevA = va;
          prevB = vb;
        }
      }
      expect(changedA.length, greaterThan(0));
      expect(changedA, equals(changedB));
      expect(gridIndex(125, 8), equals(1));
      expect(gridIndex(124.9, 8), equals(0));
    });

    test('reports fps from gridOf for a stepped move and undefined for a plain move', () {
      final move = stepped(linearX, fps: 12);
      expect(gridOf(move), equals(12));
      expect(gridOf(linearX), isNull);
      // `gridOf(null)` and `gridOf({})` are skipped: Dart's gridOf takes a Move, so neither type-checks.
    });

    test('throws RangeError starting with stepped: for invalid fps', () {
      expect(() => stepped(linearX, fps: 0), throwsRangeError);
      expect(() => stepped(linearX, fps: 0), throwsSteppedError());
      expect(() => stepped(linearX, fps: -8), throwsSteppedError());
      expect(() => stepped(linearX, fps: double.nan), throwsSteppedError());
      expect(
        () => stepped(linearX, fps: double.infinity),
        throwsSteppedError(),
      );
    });
  });
}
