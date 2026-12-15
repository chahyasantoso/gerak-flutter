import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/bench.dart' show Node;

final class _Unused implements World {
  const _Unused();
  @override
  Pose poseOf(Identified element, double time) => throw StateError('unused');
}

const unusedWorld = _Unused();

// The TS params `{ by: { x, y } }` are the Dart port's `ShiftParams(x:, y:)`.
void main() {
  group('E33: shift springs an added offset back to 0', () {
    test(
      'starts at start.pose + by, keeps speed, lands on 0 and returns null',
      () {
        const start = Start(
          at: 0,
          pose: {'x': 10, 'y': -5},
          speed: {'x': -40, 'y': 20},
          mode: LaneMode.replace,
        );
        const by = ShiftParams(x: 50, y: -30);
        final atZero = shift(0, start, by, unusedWorld);
        expect(atZero, equals({'x': 60.0, 'y': -35.0}));

        final atMid = shift(100, start, by, unusedWorld);
        expect(atMid, isNotNull);
        expect((atMid?['x'] ?? 0).abs(), lessThan(60));

        var landedAt = -1.0;
        var endedAt = -1.0;
        for (var t = 0.0; t <= 3000; t += 1) {
          final pose = shift(t, start, by, unusedWorld);
          if (pose == null) {
            endedAt = t;
            break;
          }
          if (pose['x'] == 0 && pose['y'] == 0 && landedAt == -1) landedAt = t;
        }
        expect(landedAt, greaterThan(0));
        expect(endedAt, equals(landedAt + 1));
      },
    );

    test('moves only the axes present in by', () {
      const start = Start(
        at: 0,
        pose: {'x': 0, 'y': 20},
        speed: {'x': 0, 'y': 0},
        mode: LaneMode.replace,
      );
      final onlyX = shift(0, start, const ShiftParams(x: -40), unusedWorld);
      expect(onlyX, equals({'x': -40.0}));
      expect((onlyX ?? {}).containsKey('y'), isFalse);
    });

    test('adds to what is left on an add lane when shifted a second time mid-travel', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<Node>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      final a = Node('a');
      final el = engine.element(a, {'x': 0, 'y': 0});
      el.run(shift, const ShiftParams(x: -100, y: 0), lane: 'layout');
      clock.to(100);
      final before = writer.poseAt(a, 100)?['x'] ?? 0;
      expect(before, lessThan(0));
      expect(before, greaterThan(-100));

      el.run(shift, const ShiftParams(x: -50, y: 0), lane: 'layout');
      engine.draw();
      final after = writer.poseAt(a, 100)?['x'] ?? 0;
      expect(after, closeTo(before - 50, 5e-5));

      clock.to(2000);
      expect(writer.poseAt(a, 2000)?['x'], equals(0));
    });

    test('rejects non-finite by or non-positive spring params', () {
      const start = Start(
        at: 0,
        pose: {'x': 0},
        speed: {'x': 0},
        mode: LaneMode.replace,
      );
      expect(
        () => shift(0, start, const ShiftParams(x: double.nan), unusedWorld),
        throwsRangeError,
      );
      expect(
        () => shift(
          0,
          start,
          const ShiftParams(x: 10, stiffness: 0),
          unusedWorld,
        ),
        throwsRangeError,
      );
      expect(
        () =>
            shift(0, start, const ShiftParams(x: 10, damping: -1), unusedWorld),
        throwsRangeError,
      );
    });
  });
}
