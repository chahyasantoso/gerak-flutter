import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import 'support/drawn.dart';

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
      final y = movedTransform(tester).getTranslation().y;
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

  test('a finger that moves between frames leaves the time steps even', () {
    // A touch is handled just after the screen's vsync, before the frame it starts, and frames
    // start a little late by turns. Reads made then must not push the frame past its vsync time:
    // that shows as a motion that steps unevenly, a stutter, while the finger is down.
    final scheduler = _Vsyncs();
    final clock = FrameClock(binding: scheduler);
    addTearDown(clock.stop);
    final wall = Stopwatch()..start();
    void waitUntil(double ms) {
      while (wall.elapsedMicroseconds < ms * 1000) {}
    }

    const step = 10.0;
    final frames = <double>[];
    for (var i = 0; i < 24; i++) {
      final vsync = i * step;
      final late = i % 4 == 3 ? 5.0 : 0.5;
      waitUntil(vsync + late);
      final touched = clock.now();
      if (frames.isNotEmpty) {
        expect(touched, greaterThanOrEqualTo(frames.last));
      }
      frames.add(scheduler.frame(vsync, clock.now));
    }
    for (var i = 1; i < frames.length; i++) {
      expect(frames[i] - frames[i - 1], closeTo(step, 1e-6), reason: 'step $i');
    }

    // Once the frames stop, time goes on between them.
    scheduler.hasScheduledFrame = false;
    final rest = clock.now();
    waitUntil(wall.elapsedMicroseconds / 1000 + 20);
    expect(clock.now() - rest, greaterThanOrEqualTo(19));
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
        expect(
          sheet.pose['y'],
          isNot(50),
          reason: 'held until the tickers are done',
        );
      });
      now += 16;
      await tester.pump();

      expect(writer.flushes, 1);
      expect(sheet.pose['y'], 50);
      expect(part.pose['x'], 5);
      expect(movedTransform(tester).getTranslation().y, 50);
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

  group('timeDilation', () {
    tearDown(() => timeDilation = 1.0);

    testWidgets(
      'advances frame time at 1 / timeDilation without double-dilation',
      (tester) async {
        addTearDown(() => timeDilation = 1.0);
        timeDilation = 5.0;
        final clock = FrameClock();
        addTearDown(clock.stop);

        final reads = <double>[];
        for (var i = 0; i < 3; i++) {
          tester.binding.scheduleFrameCallback((_) => reads.add(clock.now()));
          await tester.pump(const Duration(milliseconds: 20));
        }

        expect(reads, hasLength(3));
        // 20 ms raw at timeDilation = 5.0 -> 4.0 ms (never 0.8 ms double-dilated).
        expect(reads[1] - reads[0], closeTo(4.0, 1e-6));
        expect(reads[2] - reads[1], closeTo(4.0, 1e-6));
      },
    );

    testWidgets(
      'scales idle reads by 1 / timeDilation and does not stall dilated frames',
      (tester) async {
        addTearDown(() => timeDilation = 1.0);
        timeDilation = 5.0;
        final clock = FrameClock();
        addTearDown(clock.stop);

        late double frame0;
        tester.binding.scheduleFrameCallback((_) => frame0 = clock.now());
        await tester.pump(const Duration(milliseconds: 20));

        final outerWatch = Stopwatch()..start();
        final idleStart = clock.now();
        final innerWatch = Stopwatch()..start();
        while (innerWatch.elapsedMicroseconds < 25000) {
          // Busy-wait ~25 ms of real wall time because FakeAsync intercepts timers.
        }
        final minWallMs = innerWatch.elapsedMicroseconds / 1000;
        final idleEnd = clock.now();
        final maxWallMs = outerWatch.elapsedMicroseconds / 1000;

        final idleDelta = idleEnd - idleStart;
        expect(idleDelta, greaterThanOrEqualTo(minWallMs / 5.0 - 0.5));
        expect(idleDelta, lessThanOrEqualTo(maxWallMs / 5.0 + 0.5));

        // Pump a raw step whose dilated vsync delta (0.6 * minWallMs, ~15 ms) is smaller than
        // the raw wall pause (~25 ms) so an undilated idle read would have stalled this frame,
        // while still exceeding the dilated idle advance (~5 ms) under normal scheduling.
        final rawStepUs = (maxWallMs * 2500).round();
        final expectedDilatedStepMs = (rawStepUs / 1000) / 5.0;
        late double frame1;
        tester.binding.scheduleFrameCallback((_) => frame1 = clock.now());
        await tester.pump(Duration(microseconds: rawStepUs));

        expect(frame1, greaterThan(idleEnd));
        expect(frame1 - frame0, closeTo(expectedDilatedStepMs, 0.05));
      },
    );

    testWidgets(
      'changing timeDilation mid-run keeps now strictly monotonic without stalling',
      (tester) async {
        addTearDown(() => timeDilation = 1.0);
        final clock = FrameClock();
        addTearDown(clock.stop);

        final allReads = <double>[];
        Future<double> pumpFrame() async {
          late double value;
          tester.binding.scheduleFrameCallback((_) => value = clock.now());
          await tester.pump(const Duration(milliseconds: 16));
          allReads.add(value);
          return value;
        }

        // Phase 1: 1.0x dilation -> 16 ms per 16 ms raw pump.
        final f0 = await pumpFrame();
        final f1 = await pumpFrame();
        expect(f1 - f0, closeTo(16.0, 1e-6));

        // Phase 2: slow down to 4.0x dilation -> 4 ms per 16 ms raw pump after epoch anchor.
        timeDilation = 4.0;
        allReads.add(clock.now());
        final f2 = await pumpFrame();
        final f3 = await pumpFrame();
        final f4 = await pumpFrame();
        expect(f3 - f2, closeTo(4.0, 1e-6));
        expect(f4 - f3, closeTo(4.0, 1e-6));

        // Phase 3: return to 1.0x dilation -> 16 ms per 16 ms raw pump, no backward jump.
        timeDilation = 1.0;
        allReads.add(clock.now());
        final f5 = await pumpFrame();
        final f6 = await pumpFrame();
        final f7 = await pumpFrame();
        expect(f6 - f5, closeTo(16.0, 1e-6));
        expect(f7 - f6, closeTo(16.0, 1e-6));

        allReads.add(clock.now());
        for (var i = 1; i < allReads.length; i++) {
          expect(
            allReads[i],
            greaterThanOrEqualTo(allReads[i - 1]),
            reason:
                'read $i (${allReads[i]}) moved backward from ${allReads[i - 1]}',
          );
        }
      },
    );

    testWidgets(
      'honors timeDilation already greater than 1.0 before FrameClock construction',
      (tester) async {
        addTearDown(() => timeDilation = 1.0);
        timeDilation = 4.0;
        final outerWatch = Stopwatch()..start();
        final clock = FrameClock();
        addTearDown(clock.stop);

        final innerWatch = Stopwatch()..start();
        while (innerWatch.elapsedMicroseconds < 20000) {
          // Allow real wall time to pass before the very first read on the new clock.
        }
        final minWallMs = innerWatch.elapsedMicroseconds / 1000;
        final initialIdle = clock.now();
        final maxWallMs = outerWatch.elapsedMicroseconds / 1000;

        expect(initialIdle, greaterThanOrEqualTo(minWallMs / 4.0 - 0.5));
        expect(initialIdle, lessThanOrEqualTo(maxWallMs / 4.0 + 0.5));

        final frameReads = <double>[];
        for (var i = 0; i < 3; i++) {
          tester.binding.scheduleFrameCallback(
            (_) => frameReads.add(clock.now()),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }

        expect(frameReads.first, greaterThanOrEqualTo(initialIdle));
        expect(frameReads[1] - frameReads[0], closeTo(5.0, 1e-6));
        expect(frameReads[2] - frameReads[1], closeTo(5.0, 1e-6));
      },
    );
  });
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

/// A scheduler whose frames begin when the test says, at the vsync time it gives.
final class _Vsyncs extends Fake implements SchedulerBinding {
  @override
  SchedulerPhase schedulerPhase = SchedulerPhase.idle;

  @override
  bool hasScheduledFrame = true;

  @override
  Duration currentFrameTimeStamp = Duration.zero;

  final List<FrameCallback> _after = [];

  @override
  void addPostFrameCallback(
    FrameCallback callback, {
    String debugLabel = 'callback',
  }) => _after.add(callback);

  double frame(double vsyncMs, double Function() read) {
    currentFrameTimeStamp = Duration(microseconds: (vsyncMs * 1000).round());
    schedulerPhase = SchedulerPhase.transientCallbacks;
    final time = read();
    schedulerPhase = SchedulerPhase.idle;
    for (final callback in [..._after]) {
      callback(currentFrameTimeStamp);
    }
    _after.clear();
    return time;
  }
}
