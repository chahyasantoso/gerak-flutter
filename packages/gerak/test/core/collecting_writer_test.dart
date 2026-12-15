import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

void main() {
  group('the collecting writer', () {
    test('stores a copy of each pose with the time it was written at', () {
      final clock = ManualClock(3);
      final writer = CollectingWriter<String>(clock);
      final pose = <String, double>{'x': 1};
      writer.write('a', pose);
      pose['x'] = 99;
      clock.to(8);
      writer.detach('a');
      writer.flush();

      expect(
        [
          for (final w in writer.writes) [w.time, w.node, w.pose],
        ],
        equals([
          [
            3,
            'a',
            {'x': 1},
          ],
        ]),
      );
      expect(
        [
          for (final d in writer.detached) [d.time, d.node, d.keep],
        ],
        equals([
          [8, 'a', false],
        ]),
      );
      expect(writer.flushes, equals([8]));
    });

    test('answers the latest pose of a node at or before a time', () {
      final clock = ManualClock();
      final writer = CollectingWriter<String>(clock);
      clock.to(10);
      writer.write('a', {'x': 1});
      writer.write('b', {'x': 5});
      clock.to(20);
      writer.write('a', {'x': 2});

      expect(writer.poseAt('a', 9), isNull);
      expect(writer.poseAt('a', 15), equals({'x': 1}));
      expect(writer.poseAt('a', 20), equals({'x': 2}));
      expect(writer.poseAt('b', 30), equals({'x': 5}));
    });
  });
}
