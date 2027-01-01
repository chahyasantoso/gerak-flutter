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

/// On a value: the pose `at` the value's number.
final onValue = Move<Pose Function(double t)>((t, _, at, _) => at(t));

/// A [MidFrameClock] that holds mid-frame draws, as Flutter's does while the frame's tickers run,
/// until [release] calls them.
final class HoldingClock extends MidFrameClock implements HoldingFrameClock {
  bool holding = true;
  final List<void Function()> held = [];

  @override
  bool holdDraw(void Function() draw) {
    if (!holding) return false;
    held.add(draw);
    return true;
  }

  /// Calls the held draws, as Flutter does once the tickers are done.
  void release() {
    final draws = [...held];
    held.clear();
    for (final draw in draws) {
      draw();
    }
  }
}

void main() {
  group('changes part way through a frame on a clock that holds the draw', () {
    test('are drawn once, together, when the clock lets the draw go', () {
      final clock = HoldingClock();
      final writer = CollectingWriter<Node>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      final route = engine.value(0);
      final sheet = engine.element(Node('sheet'), {'y': 0});
      final dim = engine.element(Node('dim'), {'opacity': 0});
      sheet.run(onValue, (double t) => {'y': 100 * t}, time: route);
      dim.run(onValue, (double t) => {'opacity': t}, time: route);
      clock.inner.to(100);
      writer.writes.clear();
      writer.flushes.clear();

      // As a route's ticker, after the engine's tick, sets the route and then another value.
      clock.midFrame = true;
      route.set(0.5);
      final other = engine.value(0);
      other.set(1);
      expect(writer.writes, isEmpty);

      clock.release();

      expect(writer.flushes, hasLength(1));
      expect(writer.poseAt(sheet.node, 100), {'y': 50});
      expect(writer.poseAt(dim.node, 100), {'opacity': 0.5});
    });

    test(
      'are drawn by a draw before the held one, which then draws nothing',
      () {
        final clock = HoldingClock();
        final writer = CollectingWriter<Node>(clock);
        final engine = createEngine(clock: clock, writer: writer);
        final route = engine.value(0);
        final sheet = engine.element(Node('sheet'), {'y': 0});
        sheet.run(onValue, (double t) => {'y': 100 * t}, time: route);
        clock.inner.to(100);
        writer.writes.clear();

        // As a route's ticker that runs before the engine's tick in the frame.
        clock.midFrame = true;
        route.set(0.5);
        engine.draw();
        expect(writer.poseAt(sheet.node, 100), {'y': 50});
        writer.writes.clear();

        clock.release();

        expect(writer.writes, isEmpty);
      },
    );

    test('are drawn at once when the clock is past holding, as while widgets build', () {
      final clock = HoldingClock()..holding = false;
      final writer = CollectingWriter<Node>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      final el = engine.element(Node('price'), {'y': 0});
      clock.inner.to(100);
      writer.writes.clear();

      clock.midFrame = true;
      el.run(
        Move<Object?>((t, _, _, _) => t > 300 ? null : {'y': 40 - t / 10}),
        null,
      );

      expect(writer.writes.map((w) => w.pose), [
        {'y': 40},
      ]);
    });

    test('between frames wait for the next tick, as before', () {
      final clock = HoldingClock();
      final writer = CollectingWriter<Node>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      final el = engine.element(Node('price'), {'y': 0});
      clock.inner.to(100);
      writer.writes.clear();

      el.run(easeTo, const EaseToParams(to: {'y': 40}, ms: 200));

      expect(clock.held, isEmpty);
      expect(writer.writes, isEmpty);
      expect(clock.inner.pending(), isTrue);
    });
  });

  group('an element made part way through a frame', () {
    test('shows its rest at once, without a draw of the others', () {
      final clock = MidFrameClock();
      final writer = CollectingWriter<Node>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      var composed = 0;
      final other = engine.element(Node('other'), {'x': 0});
      other.run(
        Move<Object?>((t, _, _, _) {
          composed += 1;
          return {'x': t};
        }),
        null,
      );
      clock.inner.to(100);
      writer.writes.clear();
      writer.flushes.clear();
      final before = composed;

      // As a page's widgets, while they build, each make elements of their own.
      clock.midFrame = true;
      final a = engine.element(Node('roll out'), {'opacity': 0});
      final b = engine.element(Node('roll in'), const {});

      expect(writer.writes.map((w) => w.node), [a.node, b.node]);
      expect(writer.writes.map((w) => w.pose), [
        {'opacity': 0},
        <String, double>{},
      ]);
      expect(writer.flushes, hasLength(2));
      expect(composed, before);
      expect(clock.inner.pending(), isTrue);
    });

    test('runs a move started on it at once, from its first frame', () {
      final clock = MidFrameClock();
      final writer = CollectingWriter<Node>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      clock.inner.to(100);

      clock.midFrame = true;
      final el = engine.element(Node('roll in'), {'opacity': 0});
      el.run(
        Move<Object?>((t, _, _, _) => t > 300 ? null : {'y': 40 - t / 10}),
        null,
      );

      expect(writer.poseAt(el.node, 100), {'opacity': 0, 'y': 40});
      clock.midFrame = false;
      clock.inner.step(100);
      expect(writer.poseAt(el.node, 200), {'opacity': 0, 'y': 30});
    });
  });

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
