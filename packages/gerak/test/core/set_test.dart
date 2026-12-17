import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

final class _CutSpyWriter extends Writer<Node> {
  final List<(double time, String op, Pose? pose)> log = [];
  final double Function() _now;

  _CutSpyWriter(this._now);

  @override
  void cut(Node node) {
    log.add((_now(), 'cut', null));
  }

  @override
  void write(Node node, Pose pose) {
    log.add((_now(), 'write', Pose.of(pose)));
  }

  @override
  void detach(Node node, {bool keep = false}) {}
}

final class _MidFrameClock implements FrameAwareClock {
  final ManualClock inner;
  @override
  bool midFrame = true;

  _MidFrameClock([double start = 0]) : inner = ManualClock(start);

  @override
  double now() => inner.now();

  @override
  void schedule(void Function() tick) => inner.schedule(tick);
}

void main() {
  group('element.set', () {
    test('marks a cut and lands at pose immediately, overtaking prior runs on those keys', () {
      final clock = ManualClock(0);
      final writer = _CutSpyWriter(clock.now);
      final engine = createEngine<Node>(clock: clock, writer: writer);
      final node = Node('box');
      final el = engine.element(node, const {'x': 0, 'y': 0});

      el.run(easeTo, const EaseToParams(to: {'x': 100, 'y': 50}, ms: 200));
      clock.to(50);
      writer.log.clear();

      clock.to(60);
      el.set(const {'x': 10});
      clock.to(70);

      expect(
        writer.log.where((e) => e.$1 == 70 && e.$2 == 'cut'),
        hasLength(1),
      );
      final writeAt70 = writer.log.lastWhere(
        (e) => e.$1 == 70 && e.$2 == 'write',
      );
      expect(writeAt70.$3!['x'], equals(10));
      expect(writeAt70.$3!['y'], greaterThan(0));
      expect(writeAt70.$3!['y'], lessThan(50));

      // Drive to end: x stays at 10 while y finishes at 50, then engine sleeps.
      for (var t = 80.0; t <= 250.0; t += 10.0) {
        clock.to(t);
      }
      expect(writer.log.last.$3!['x'], equals(10));
      expect(writer.log.last.$3!['y'], closeTo(50, 1e-9));
      expect(clock.pending(), isFalse);
    });

    test('draws cut + new pose atomically mid-frame and lets engine sleep', () {
      final clock = _MidFrameClock(100);
      final writer = _CutSpyWriter(clock.now);
      final engine = createEngine<Node>(clock: clock, writer: writer);
      final el = engine.element(Node('dial'), const {'rotateY': 180});
      writer.log.clear();

      el.set(const {'rotateY': 0});

      // Only one write at 100, preceded by cut (not two separate draws).
      expect(writer.log, hasLength(2));
      expect(writer.log[0].$2, equals('cut'));
      expect(writer.log[1].$2, equals('write'));
      expect(writer.log[1].$3, equals({'rotateY': 0.0}));

      clock.inner.step(16);
      expect(clock.inner.pending(), isFalse);
    });

    test('round-trips through record and replay including cut', () {
      final b = bench();
      final node = Node('item');
      final recording = record(b.engine);
      final el = b.engine.element(node, const {'x': 0, 'y': 10});
      el.run(springTo, const SpringToParams(to: {'x': 120}));

      final times = everyMs(0, 300);
      drive(b.clock, times, {100: () => el.set(const {'x': 25})});
      recording.stop();

      final replayedClock = ManualClock(0);
      final replayedWriter = CollectingWriter<Node>(replayedClock);
      replay(
        recording.calls,
        clock: replayedClock,
        writer: replayedWriter,
        times: times,
      );

      expect(b.writer.poseAt(node, 101), equals({'x': 25, 'y': 10}));
      expect(replayedWriter.poseAt(node, 101), equals({'x': 25, 'y': 10}));
      expect(
        replayedWriter.cuts.where((c) => c.time == 101 && c.node == node),
        isNotEmpty,
      );
    });

    test('rejects non-finite pose values before mutating state', () {
      final b = bench();
      final el = b.engine.element(Node('x'), const {'x': 0});
      expect(
        () => el.set(const {'x': double.nan}),
        throwsRangeError,
      );
    });
  });
}
