import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/src/core/starts.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

void stepFrames(ManualClock clock, double until, [double dt = 16]) {
  while (clock.now() < until) {
    clock.step(dt);
  }
}

/// The writes as plain lists, so `equals` compares them deeply.
List<Object?> writesOf(CollectingWriter<String> writer) => [
  for (final w in writer.writes) [w.time, w.node, w.pose],
];

List<Object?> detachedOf(CollectingWriter<String> writer) => [
  for (final d in writer.detached)
    {'node': d.node, 'time': d.time, 'keep': d.keep},
];

void main() {
  group('E85: remove at a time', () {
    test('without exit gives the same writes and detach time as remove called at T, with nothing detached before T', () {
      final clockA = ManualClock(0);
      final writerA = CollectingWriter<String>(clockA);
      final engineA = createEngine(clock: clockA, writer: writerA);
      final elA = engineA.element('card', const {'x': 0});
      elA.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 400));
      elA.remove(at: 200);

      final clockB = ManualClock(0);
      final writerB = CollectingWriter<String>(clockB);
      final engineB = createEngine(clock: clockB, writer: writerB);
      final elB = engineB.element('card', const {'x': 0});
      elB.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 400));

      for (double t = 16; t <= 400; t += 16) {
        clockA.to(t);
        if (t >= 200 && t - 16 < 200) {
          clockB.set(200);
          elB.remove();
        }
        clockB.to(t);
        if (t < 200) expect(writerA.detached, isEmpty);
      }

      expect(writesOf(writerA), equals(writesOf(writerB)));
      expect(detachedOf(writerA), equals(detachedOf(writerB)));
      expect(writerA.detached, hasLength(1));
      expect(writerA.detached[0].time, greaterThanOrEqualTo(200));
    });

    test('with throwOut exit gives the same poses frame by frame and same detach time as remove called at T', () {
      const exitParams = ThrowOutParams(vx: 120, vy: -300, ms: 300);

      final clockA = ManualClock(0);
      final writerA = CollectingWriter<String>(clockA);
      final engineA = createEngine(clock: clockA, writer: writerA);
      final elA = engineA.element('card', const {'x': 0, 'y': 0, 'opacity': 1});
      elA.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 400));
      elA.removeWith(throwOut, exitParams, at: 200);

      final clockB = ManualClock(0);
      final writerB = CollectingWriter<String>(clockB);
      final engineB = createEngine(clock: clockB, writer: writerB);
      final elB = engineB.element('card', const {'x': 0, 'y': 0, 'opacity': 1});
      elB.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 400));

      for (double t = 16; t <= 700; t += 16) {
        clockA.to(t);
        if (t >= 200 && t - 16 < 200) {
          clockB.set(200);
          elB.removeWith(throwOut, exitParams);
        }
        clockB.to(t);
      }

      expect(writesOf(writerA), equals(writesOf(writerB)));
      expect(detachedOf(writerA), equals(detachedOf(writerB)));
      expect(writerA.detached, hasLength(1));
      expect(writerA.detached[0].time, greaterThanOrEqualTo(500));
    });

    test(
      'allows a run started between remove(at:) and T to run and be written',
      () {
        final clock = ManualClock(0);
        final writer = CollectingWriter<String>(clock);
        final engine = createEngine(clock: clock, writer: writer);
        final el = engine.element('card', const {'x': 0});
        el.remove(at: 200);

        clock.to(50);
        el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 100));
        clock.to(100);

        expect(writer.detached, isEmpty);
        expect(writer.poseAt('card', 100)?['x'], greaterThan(0));

        clock.to(200);
        expect(writer.detached, hasLength(1));
      },
    );

    test('ignores a second remove while one is already waiting', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      final el = engine.element('card', const {'x': 0});
      el.remove(at: 200);
      el.remove(at: 50);

      clock.to(100);
      expect(writer.detached, isEmpty);

      clock.to(200);
      expect(writer.detached, hasLength(1));
    });

    test('treats at in the past as now', () {
      final clock = ManualClock(100);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      final el = engine.element('card', const {'x': 0});
      el.remove(at: 20);

      clock.step(16);
      expect(
        detachedOf(writer),
        equals([
          {'node': 'card', 'time': 116, 'keep': false},
        ]),
      );
    });

    test('never calls a move scheduled after removal and forget() removes entries while keeping heap order', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      final el = engine.element('card', const {'x': 0});
      // A call counter stands in for vi.fn.
      var calls = 0;
      final move = Move<Object?>((t, _, _, _) {
        calls += 1;
        return t > 100 ? null : {'x': t};
      });
      el.run(move, null, at: 2000);
      el.remove(at: 1000);

      stepFrames(clock, 2500, 100);
      expect(writer.detached, hasLength(1));
      expect(calls, 0);

      // Unit test of Starts.forget: drops all entries for one item, keeps heap order for the rest.
      final starts = Starts<String>();
      starts.push(30, 'a');
      starts.push(10, 'b');
      starts.push(20, 'a');
      starts.push(40, 'c');
      starts.push(15, 'd');
      starts.forget('a');

      final order = <Map<String, Object>>[];
      for (var next = starts.first(); next != null; next = starts.first()) {
        order.add({'at': next.at, 'item': next.item});
        starts.shift();
      }
      expect(
        order,
        equals([
          {'at': 10, 'item': 'b'},
          {'at': 15, 'item': 'd'},
          {'at': 40, 'item': 'c'},
        ]),
      );

      starts.push(5, 'only');
      starts.forget('only');
      expect(starts.first(), isNull);
    });

    test('replays recorded timed removals identically', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine(clock: clock, writer: writer);
      final rec = record(engine);

      final el = engine.element('card', const {'x': 0, 'opacity': 1});
      el.run(easeTo, const EaseToParams(to: {'x': 80}, ms: 300));
      el.removeWith(
        easeTo,
        const EaseToParams(to: {'opacity': 0}, ms: 100),
        at: 150,
      );

      final times = <double>[];
      for (double t = 16; t <= 400; t += 16) {
        times.add(t);
        clock.to(t);
      }
      rec.stop();

      final replayedClock = ManualClock(0);
      final replayedWriter = CollectingWriter<String>(replayedClock);
      replay(
        rec.calls,
        clock: replayedClock,
        writer: replayedWriter,
        times: times,
      );

      expect(writesOf(replayedWriter), equals(writesOf(writer)));
      expect(detachedOf(replayedWriter), equals(detachedOf(writer)));
    });
  });
}
