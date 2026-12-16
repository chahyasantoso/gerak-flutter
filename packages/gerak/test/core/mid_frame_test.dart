import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

/// A [ManualClock] that can say it is part way through drawing a frame, as Flutter's does
/// while it builds.
final class MidFrameClock implements FrameAwareClock {
  final ManualClock inner = ManualClock(0);
  @override
  bool midFrame = false;
  int scheduled = 0;

  @override
  double now() => inner.now();

  @override
  void schedule(void Function() tick) {
    scheduled += 1;
    inner.schedule(tick);
  }
}

void main() {
  group('a run started part way through a frame', () {
    test('is drawn at once, so its first pose shows in that frame', () {
      final clock = MidFrameClock();
      final writer = CollectingWriter<Node>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      final node = Node('price');
      final el = engine.element(node, {'y': 0});
      clock.inner.to(100);
      writer.writes.clear();

      clock.midFrame = true;
      el.run(
        Move<Object?>((t, _, _, _) => t > 300 ? null : {'y': 40 - t / 10}),
        null,
      );

      expect(
        writer.writes.map((w) => w.pose),
        equals([
          {'y': 40},
        ]),
      );
    });

    test('between frames waits for the next tick, as before', () {
      final clock = MidFrameClock();
      final writer = CollectingWriter<Node>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      final el = engine.element(Node('price'), {'y': 0});
      clock.inner.to(100);
      writer.writes.clear();

      el.run(easeTo, const EaseToParams(to: {'y': 40}, ms: 200));

      expect(writer.writes, isEmpty);
      expect(clock.inner.pending(), isTrue);
    });

    test('drawn from inside a draw does not draw again inside it', () {
      final clock = MidFrameClock();
      final writer = CollectingWriter<Node>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      final a = engine.element(Node('a'), {'x': 0});
      final b = engine.element(Node('b'), {'x': 0});
      var started = false;
      clock.midFrame = true;
      a.run(
        Move<Object?>((t, _, _, _) {
          if (!started) {
            started = true;
            b.run(easeTo, const EaseToParams(to: {'x': 10}, ms: 100));
          }
          return t > 100 ? null : {'x': t / 10};
        }),
        null,
      );
      clock.inner.step(50);

      expect(started, isTrue);
      expect(writer.writes.where((w) => w.node == b.node), isNotEmpty);
    });
  });
}
