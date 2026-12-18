import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

void main() {
  testWidgets('a scheduled tick runs once at the next frame', (tester) async {
    final clock = FrameClock();
    var ticks = 0;
    void tick() => ticks += 1;
    clock.schedule(tick);
    clock.schedule(tick);
    expect(ticks, 0);
    await tester.pump();
    expect(ticks, 1);
    await tester.pump();
    expect(ticks, 1);
  });

  testWidgets('drives an engine frame by frame until the motion settles', (
    tester,
  ) async {
    var now = 0.0;
    final clock = FrameClock(now: () => now);
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    final node = GerakNode();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Moved(node: node, child: const SizedBox(width: 10, height: 10)),
      ),
    );
    engine
        .element(node, const {'x': 0})
        .run(springTo, const SpringToParams(to: {'x': 80}));
    var frames = 0;
    while (frames < 300) {
      now += 1000 / 60;
      await tester.pump(const Duration(microseconds: 16667));
      frames += 1;
      if (!tester.binding.hasScheduledFrame) break;
    }
    expect(node.pose['x'], closeTo(80, 0.01));
    expect(frames, lessThan(300));
  });

  testWidgets(
    'a run started in didUpdateWidget shows its first pose in that frame',
    (tester) async {
      var now = 0.0;
      final engine = createEngine(
        clock: FrameClock(now: () => now),
        writer: WidgetWriter(),
      );
      final node = GerakNode();
      final el = engine.element(node, const {'y': 0});
      Widget at(int value) => Directionality(
        textDirection: TextDirection.ltr,
        child: _Rolls(value: value, element: el, node: node),
      );
      await tester.pumpWidget(at(1));
      now = 100;
      await tester.pumpWidget(at(2));
      final y = tester
          .widget<Transform>(find.byType(Transform))
          .transform
          .getTranslation()
          .y;
      expect(y, closeTo(30, 1e-9));
      for (var i = 0; i < 5 && tester.binding.hasScheduledFrame; i++) {
        now += 200;
        await tester.pump();
      }
    },
  );

  testWidgets('now holds still for the whole of a frame', (tester) async {
    var now = 0.0;
    final clock = FrameClock(now: () => now);
    final reads = <double>[];
    tester.binding.scheduleFrameCallback((_) {
      reads.add(clock.now());
      now += 5;
      reads.add(clock.now());
    });
    await tester.pump();
    expect(reads, [0, 0]);
    expect(clock.now(), 5);
  });

  testWidgets('default now tracks monotonic vsync timestamps across frames', (
    tester,
  ) async {
    final clock = FrameClock();
    addTearDown(clock.stop);
    final reads = <double>[];
    for (var i = 0; i < 3; i++) {
      tester.binding.scheduleFrameCallback((_) => reads.add(clock.now()));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(reads, hasLength(3));
    expect(reads[1] - reads[0], closeTo(16, 1e-6));
    expect(reads[2] - reads[1], closeTo(16, 1e-6));
    // Between frames, idle reads never move backward.
    expect(clock.now(), greaterThanOrEqualTo(reads.last));
  });

  testWidgets(
    "values a ticker sets after the engine's tick are drawn once, together, and show that frame",
    (tester) async {
      // As a page's route ticker that sets the route and then another value each frame.
      var now = 0.0;
      final clock = FrameClock(now: () => now);
      final writer = _CountingWriter();
      final engine = createEngine(clock: clock, writer: writer);
      final route = engine.value(0);
      final inside = engine.value(0);
      final sheet = GerakNode(name: 'sheet');
      final part = GerakNode(name: 'part');
      engine
          .element(sheet, const {'y': 0})
          .run(_onValue, (double t) => {'y': 100 * t}, time: route);
      engine
          .element(part, const {'x': 0})
          .run(_onValue, (double t) => {'x': 10 * t}, time: inside);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              Moved(node: sheet, child: const SizedBox.square(dimension: 10)),
              Moved(node: part, child: const SizedBox.square(dimension: 10)),
            ],
          ),
        ),
      );
      await tester.pump();
      writer.flushes = 0;

      // Scheduled after the engine has no tick waiting, so it runs alone in the next frame.
      tester.binding.scheduleFrameCallback((_) {
        route.set(0.5);
        inside.set(0.5);
        expect(sheet.pose['y'], isNot(50), reason: 'held until the tickers are done');
      });
      now += 16;
      await tester.pump();

      expect(writer.flushes, 1);
      expect(sheet.pose['y'], 50);
      expect(part.pose['x'], 5);
      final shown = tester.widgetList<Transform>(find.byType(Transform)).first;
      expect(shown.transform.getTranslation().y, 50);
      engine.dispose();
      clock.stop();
    },
  );

  testWidgets(
    'a run a watcher starts in the tick is drawn there, not by a build later in the frame',
    (tester) async {
      // As in the shop when a present lands in the sack: a watcher the tick calls raises the count
      // a RollingCount shows and bumps the button beside it. The count's roll, started while it
      // builds, must not write the button, which Flutter only lets it mark below itself.
      var now = 0.0;
      final clock = FrameClock(now: () => now);
      final engine = createEngine(clock: clock, writer: WidgetWriter());
      final button = GerakNode(name: 'button');
      final bump = engine.element(button, const {});
      final count = ValueNotifier(1);
      addTearDown(count.dispose);
      var landed = false;
      engine.watch(engine.time(), (t) {
        if (landed || t < 100) return;
        landed = true;
        count.value += 1;
        bump.run(
          kick,
          const KickParams(speed: {'scale': 7}, stiffness: 420, damping: 13),
        );
      });
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ValueListenableBuilder<int>(
            valueListenable: count,
            builder: (context, n, _) => Stack(
              children: [
                Moved(
                  node: button,
                  child: const SizedBox.square(dimension: 48),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: RollingCount('$n', engine: engine),
                ),
              ],
            ),
          ),
        ),
      );
      for (var i = 0; i < 20 && !landed; i++) {
        now += 16;
        await tester.pump();
      }

      expect(landed, isTrue);
      expect(tester.takeException(), isNull);
      expect(button.pose, contains('scale'));
      engine.dispose();
      clock.stop();
    },
  );
}

/// On a value: the pose `at` the value's number.
final _onValue = Move<Pose Function(double t)>((t, _, at, _) => at(t));

/// A [WidgetWriter] that counts the engine's draws that wrote something.
final class _CountingWriter extends Writer<GerakNode> {
  final WidgetWriter _inner = WidgetWriter();
  int flushes = 0;

  @override
  void write(GerakNode node, Pose pose) => _inner.write(node, pose);

  @override
  void cut(GerakNode node) => _inner.cut(node);

  @override
  void detach(GerakNode node, {bool keep = false}) =>
      _inner.detach(node, keep: keep);

  @override
  void flush() {
    flushes += 1;
    _inner.flush();
  }
}

/// Rolls its node up from 30 px below whenever [value] changes, as a counter's new digit does.
final class _Rolls extends StatefulWidget {
  final int value;
  final GerakElement<Object?> element;
  final GerakNode node;
  const _Rolls({
    required this.value,
    required this.element,
    required this.node,
  });

  @override
  State<_Rolls> createState() => _RollsState();
}

final class _RollsState extends State<_Rolls> {
  @override
  void didUpdateWidget(_Rolls old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value) return;
    widget.element.run(
      Move<Object?>((t, _, _, _) => t > 300 ? null : {'y': 30 - t / 10}),
      null,
    );
  }

  @override
  Widget build(BuildContext context) =>
      Moved(node: widget.node, child: Text('${widget.value}'));
}
