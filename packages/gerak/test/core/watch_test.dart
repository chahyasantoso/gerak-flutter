import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

/// Steps the clock frame by frame at [fps] from frame [from] through frame [to], calling [each] after every frame.
void frames(
  ManualClock clock,
  double fps,
  double from,
  double to,
  void Function(double time) each,
) {
  for (var i = from + 1; i <= to; i += 1) {
    final time = (i * 1000) / fps;
    clock.to(time);
    each(time);
  }
}

final class _LoggedWriter extends Writer<Node> {
  final List<String> log = [];

  @override
  void write(Node node, Pose pose) {
    log.add('write ${node.name}');
  }

  @override
  void flush() {
    log.add('flush');
  }

  @override
  void detach(Node node, {bool keep = false}) {}
}

/// Passes writes and detaches to [inner] and counts flushes instead of passing them on.
final class _CountingWriter extends Writer<Node> {
  final Writer<Node> inner;
  int flushes = 0;

  _CountingWriter(this.inner);

  @override
  void write(Node node, Pose pose) => inner.write(node, pose);

  @override
  void detach(Node node, {bool keep = false}) => inner.detach(node);

  @override
  void flush() {
    flushes += 1;
  }
}

Matcher throwsArgumentErrorWith(String message) =>
    throwsA(isA<ArgumentError>().having((e) => e.message, 'message', message));

void main() {
  group('E64: engine.watch and engine.time', () {
    test(
      'fires on the first tick with the current value, not inside watch',
      () {
        final b = bench();
        final v = b.engine.value(3);
        final seen = <double>[];
        b.engine.watch(v, seen.add);
        expect(seen, isEmpty);
        b.clock.step(16);
        expect(seen, equals([3]));
      },
    );

    test('fires once on the next tick after a set, with the last value, and never on idle ticks', () {
      final b = bench();
      final v = b.engine.value(0);
      final seen = <double>[];
      b.engine.watch(v, seen.add);
      b.clock.step(16);
      b.clock.step(16);
      b.clock.step(16);
      expect(seen, equals([0]));
      v.set(5);
      b.clock.step(16);
      expect(seen, equals([0, 5]));
      v.set(6);
      v.set(7);
      b.clock.step(16);
      expect(seen, equals([0, 5, 7]));
      expect(b.clock.pending(), false);
      v.set(7);
      b.clock.step(16);
      expect(seen, equals([0, 5, 7]));
    });

    test('runs after the writes and before the flush, and a tick where only a watch fired flushes', () {
      final clock = ManualClock(0);
      final writer = _LoggedWriter();
      final log = writer.log;
      final engine = createEngine<Node>(clock: clock, writer: writer);
      final element = engine.element(Node('a'), const {'x': 0});
      element.run(hold, <String, double>{'x': 1});
      final v = engine.value(0);
      engine.watch(v, (n) => log.add('watch ${_num(n)}'));
      clock.step(16);
      expect(log.sublist(log.length - 2), equals(['watch 0', 'flush']));
      expect(
        log.sublist(0, log.length - 2).every((line) => line == 'write a'),
        true,
      );
      expect(log.length, greaterThan(2));
      log.clear();
      v.set(2);
      clock.step(16);
      expect(log, equals(['watch 2', 'flush']));
    });

    test('keeps ticking for a watched smoothed value until it lands, ending on the target', () {
      final b = bench();
      final v = b.engine.value(0);
      final s = b.engine.smooth(v);
      final seen = <double>[];
      b.engine.watch(s, seen.add);
      b.clock.step(16);
      v.set(100);
      var ticks = 0;
      while (b.clock.pending() && ticks < 10000) {
        b.clock.step(16);
        ticks += 1;
      }
      expect(ticks, greaterThan(5));
      expect(ticks, lessThan(10000));
      expect(b.clock.pending(), false);
      expect(seen.last, 100);
    });

    test(
      'time() is one object, follows the clock and keeps ticking every frame',
      () {
        final b = bench();
        final time = b.engine.time();
        expect(b.engine.time(), same(time));
        expect(time.current, 0);
        final seen = <double>[];
        b.engine.watch(time, seen.add);
        frames(b.clock, 62.5, 0, 4, (_) {});
        expect(seen, equals([16, 32, 48, 64]));
        expect(time.current, 64);
        expect(b.clock.pending(), true);
      },
    );

    test('gives equal values at the ticks 60 and 30 fps share', () {
      ({Map<double, double> smooth, List<double> set}) run(double fps) {
        final b = bench();
        final v = b.engine.value(0);
        final s = b.engine.smooth(v);
        final smooth = <double, double>{};
        final set = <double>[];
        b.engine.watch(s, (n) => smooth[b.clock.now()] = n);
        b.engine.watch(v, set.add);
        double frame = 0;
        final sets = <double, double>{100: 40, 300: -20, 500: 80, 2000: 80};
        for (final MapEntry(key: at, value: n) in sets.entries) {
          final until = (at * fps) / 1000;
          frames(b.clock, fps, frame, until, (_) {});
          frame = until;
          v.set(n);
        }
        return (smooth: smooth, set: set);
      }

      final fast = run(60);
      final slow = run(30);
      expect(fast.set, equals(slow.set));
      var shared = 0;
      for (final MapEntry(key: time, value: n) in slow.smooth.entries) {
        final match = fast.smooth[time];
        if (match == null) continue;
        expect(match, closeTo(n, 0.5e-9));
        shared += 1;
      }
      expect(shared, greaterThan(10));
    });

    test('stop ends the calls and the ticking, and is idempotent', () {
      final b = bench();
      final seen = <double>[];
      final stop = b.engine.watch(b.engine.time(), seen.add);
      b.clock.step(16);
      stop();
      stop();
      b.clock.step(16);
      expect(seen, equals([16]));
      expect(b.clock.pending(), false);
    });

    test('a throwing fn is stopped; the others run, the flush runs and the error is rethrown', () {
      final clock = ManualClock(0);
      final writer = _LoggedWriter();
      final log = writer.log;
      final engine = createEngine<Node>(clock: clock, writer: writer);
      final v = engine.value(1);
      final boom = StateError('boom');
      var thrown = 0;
      engine.watch(v, (_) {
        thrown += 1;
        throw boom;
      });
      engine.watch(v, (n) => log.add('watch ${_num(n)}'));
      expect(() => clock.step(16), throwsA(same(boom)));
      expect(log, equals(['watch 1', 'flush']));
      v.set(2);
      clock.step(16);
      expect(thrown, 1);
      expect(log, equals(['watch 1', 'flush', 'watch 2', 'flush']));
    });

    test("time() cannot be a run's time or a lane's weight", () {
      final b = bench();
      final element = b.engine.element(Node('a'), const {'x': 0});
      final Signal time = b.engine.time();
      const message =
          "gerak: engine.time() cannot be a run's time, a lane's weight or a smooth source";
      // TS throws a TypeError; the Dart engine throws an ArgumentError with the same message.
      expect(
        () => element.run(hold, <String, double>{'x': 1}, time: time),
        throwsArgumentErrorWith(message),
      );
      expect(
        () => element.lane('tilt', mode: LaneMode.add, weightBy: time),
        throwsArgumentErrorWith(message),
      );
      // time() is a Signal, not a Value, so Dart's own type check refuses it as a smooth source
      // before the engine sees it (TS needed @ts-expect-error to reach the engine's check).
      expect(
        () => Function.apply(b.engine.smooth, [time]),
        throwsA(isA<TypeError>()),
      );
    });

    test(
      'a signal from another engine throws, a value and its time() alike',
      () {
        final b = bench();
        final other = bench();
        final element = b.engine.element(Node('a'), const {'x': 0});
        const notOurs = 'gerak: this value was not made by this engine';
        expect(
          () => b.engine.watch(other.engine.value(0), (_) {}),
          throwsArgumentErrorWith(notOurs),
        );
        expect(
          () => b.engine.watch(other.engine.time(), (_) {}),
          throwsArgumentErrorWith(notOurs),
        );
        expect(
          () => element.run(hold, <String, double>{
            'x': 1,
          }, time: other.engine.time()),
          throwsArgumentErrorWith(notOurs),
        );
      },
    );

    test('stop inside fn ends it; a watch made inside fn starts on the next tick; a set inside fn fires next tick', () {
      final b = bench();
      final v = b.engine.value(0);
      final w = b.engine.value(10);
      final seen = <String>[];
      late final void Function() stop;
      stop = b.engine.watch(v, (n) {
        seen.add('v ${_num(n)}');
        stop();
        b.engine.watch(w, (m) {
          seen.add('w ${_num(m)}');
          if (m == 10) w.set(11);
        });
      });
      b.clock.step(16);
      expect(seen, equals(['v 0']));
      b.clock.step(16);
      expect(seen, equals(['v 0', 'w 10']));
      b.clock.step(16);
      expect(seen, equals(['v 0', 'w 10', 'w 11']));
      v.set(1);
      b.clock.step(16);
      expect(seen, equals(['v 0', 'w 10', 'w 11']));
      expect(b.clock.pending(), false);
    });

    test('a smoothed value the clock jumps past its landing fires once with the target', () {
      final b = bench();
      final v = b.engine.value(0);
      final s = b.engine.smooth(v);
      final seen = <double>[];
      b.engine.watch(s, seen.add);
      b.clock.step(16);
      v.set(50);
      b.clock.step(60000);
      expect(seen, equals([0, 50]));
      expect(b.clock.pending(), false);
    });

    test(
      'a tick with a move error and a watch error rethrows the move error',
      () {
        final b = bench();
        final moveError = StateError('move');
        final watchError = StateError('watch');
        final element = b.engine.element(Node('a'), const {'x': 0});
        element.run(
          Move<Null>((t, _, _, _) {
            if (t > 0) throw moveError;
            return {'x': t};
          }),
          null,
        );
        b.engine.watch(b.engine.value(0), (_) {
          throw watchError;
        });
        expect(() => b.clock.step(16), throwsA(same(moveError)));
      },
    );

    test('a timeline flushes a scrub where only a watch fired, also seeking back, with one watch per build', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<Node>(clock);
      final counting = _CountingWriter(writer);
      final seen = <double>[];
      final timeline = createTimeline<Node>(
        clock: clock,
        writer: counting,
        ms: 1000,
        build: (engine) {
          engine.watch(engine.time(), seen.add);
        },
      );
      expect(seen, [0]);
      expect(counting.flushes, 1);
      timeline.seek(500);
      expect(seen, [0, 500]);
      expect(counting.flushes, 2);
      timeline.seek(200);
      expect(seen, [0, 500, 200]);
      expect(counting.flushes, 3);
      timeline.seek(300);
      expect(seen, [0, 500, 200, 300]);
      expect(counting.flushes, 4);
    });
  });
}

/// A number as JS template strings print it: whole numbers without a decimal point.
String _num(double n) => n == n.truncateToDouble() ? '${n.toInt()}' : '$n';
