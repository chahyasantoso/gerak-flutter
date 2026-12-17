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

  group('a change made during a draw part way through a frame', () {
    test('is drawn before that draw returns, so a later draw in the frame writes only its own', () {
      final clock = MidFrameClock();
      final writer = CollectingWriter<Node>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      final button = engine.element(Node('button'), {'scale': 1});
      final badge = engine.element(Node('badge'), {'y': 0});
      var landed = false;
      // As a present lands in a sack: a watcher the tick calls bumps the sack's button.
      engine.watch(engine.time(), (t) {
        if (landed || t < 100) return;
        landed = true;
        button.run(
          Move<Object?>(
            (t, _, _, _) => t > 200 ? null : {'scale': 2 - t / 200},
          ),
          null,
        );
      });
      clock.midFrame = true;
      clock.inner.to(100);

      expect(landed, isTrue);
      expect(writer.poseAt(button.node, 100), {'scale': 2});

      // As the badge's count rolls while widgets build later in that frame: its draw writes the
      // badge alone, not the button its widget does not show.
      writer.writes.clear();
      badge.run(
        Move<Object?>((t, _, _, _) => t > 300 ? null : {'y': 40 - t / 10}),
        null,
      );
      expect(writer.writes.map((w) => w.node), [badge.node]);
    });

    test('between frames waits for the next tick, as before', () {
      final clock = MidFrameClock();
      final writer = CollectingWriter<Node>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      final button = engine.element(Node('button'), {'scale': 1});
      var landed = false;
      engine.watch(engine.time(), (t) {
        if (landed || t < 100) return;
        landed = true;
        button.run(
          Move<Object?>(
            (t, _, _, _) => t > 200 ? null : {'scale': 2 - t / 200},
          ),
          null,
        );
      });
      clock.inner.to(100);

      expect(landed, isTrue);
      expect(writer.writes.where((w) => w.pose['scale'] == 2), isEmpty);
      expect(clock.inner.pending(), isTrue);
    });

    test(
      'draws again a few times at most when every pass makes another change',
      () {
        final clock = MidFrameClock();
        final writer = _ChainWriter();
        final engine = createEngine(clock: clock, writer: writer);
        final b = engine.element(Node('b'), {'x': 0});
        // As an app whose listener on a node moves it again each time it is written.
        var k = 0;
        writer.onWrite = (_) {
          final x = (++k).toDouble();
          b.run(Move<Object?>((t, _, _, _) => t > 100 ? null : {'x': x}), null);
        };
        clock.midFrame = true;
        b.run(Move<Object?>((t, _, _, _) => t > 100 ? null : {'x': 0.5}), null);

        expect(writer.written.length, inInclusiveRange(2, 8));
        expect(clock.inner.pending(), isTrue);
      },
    );
  });
}

/// Records the nodes written and calls [onWrite] after each write.
final class _ChainWriter extends Writer<Node> {
  final List<Node> written = [];
  void Function(Node node)? onWrite;

  @override
  void write(Node node, Pose pose) {
    written.add(node);
    onWrite?.call(node);
  }

  @override
  void detach(Node node, {bool keep = false}) {}
}
