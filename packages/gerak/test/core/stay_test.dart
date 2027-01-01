import 'dart:async';

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

const _out = EaseToParams(
  to: {'x': 100, 'opacity': 0},
  ms: 300,
  ease: Eases.linear,
);
const _rest = {'x': 0.0, 'opacity': 1.0};

/// Leaves and comes back, and tells the writer's calls in order.
final class _LogWriter extends Writer<Node> {
  final List<String> log = [];

  @override
  void write(Node node, Pose pose) => log.add('write');

  @override
  void leaving(Node node) => log.add('leaving');

  @override
  void detach(Node node, {bool keep = false}) =>
      log.add(keep ? 'keep' : 'detach');
}

void main() {
  group('element.stay', () {
    test('calls an exit off where it is, and the element is moved again', () {
      final b = bench();
      final node = Node('card');
      final el = b.engine.element(node, _rest)..removeWith(easeTo, _out);
      drive(b.clock, everyMs(0, 150));

      expect(el.stay(), isTrue);

      expect(el.inspect().leaving, isFalse);
      expect(el.inspect().pose['x'], closeTo(50, 1e-6));
      el.springTo(_rest);
      drive(b.clock, everyMs(151, 2000));
      expect(el.inspect().pose['x'], closeTo(0, 1e-3));
      expect(el.inspect().pose['opacity'], closeTo(1, 1e-3));
      expect(b.writer.detached.where((d) => !d.keep), isEmpty);
      expect(b.clock.pending(), isFalse);
    });

    test('a run that follows sets off at the speed it was leaving with', () {
      final b = bench();
      final node = Node('card');
      final el = b.engine.element(node, _rest)..removeWith(easeTo, _out);
      // Goes the same way out and is called back at the same moment, without leaving.
      final other = Node('other');
      final staying = b.engine.element(other, _rest)..run(easeTo, _out);
      drive(b.clock, everyMs(0, 150));
      el
        ..stay()
        ..springTo(_rest);
      staying.springTo(_rest);
      drive(b.clock, everyMs(151, 600));

      final times = everyMs(140, 600);
      for (final key in _rest.keys) {
        final back = track(b.writer, node, key, times, _rest);
        final expected = track(b.writer, other, key, times, _rest);
        for (var i = 0; i < times.length; i += 1) {
          expect(back[i], closeTo(expected[i], 1e-6), reason: '$key at $i');
        }
      }
    });

    test('rests where it is when nothing follows', () {
      final b = bench();
      final el = b.engine.element(Node('card'), _rest)
        ..removeWith(easeTo, _out);
      drive(b.clock, everyMs(0, 150));
      el.stay();
      drive(b.clock, everyMs(151, 400));
      // It goes on for the ms in which a run could still take its speed over.
      expect(el.inspect().pose['x'], closeTo(50, 0.5));
      expect(b.clock.pending(), isFalse);
    });

    test('leaves alone what the exit did not move', () {
      final b = bench();
      final scroll = b.engine.value(0);
      final el = b.engine.element(Node('card'), const {'y': 0, 'opacity': 1})
        ..run(onValue, (double y) => {'y': y}, time: scroll)
        ..removeWith(easeTo, const EaseToParams(to: {'opacity': 0}, ms: 300));
      b.clock.to(100);
      el.stay();
      b.clock.to(110);
      scroll.set(40);
      b.clock.to(120);
      expect(el.inspect().pose['y'], 40);
    });

    for (final (name, mode, value) in [
      ('an add lane', LaneMode.add, 30.0),
      ('a half replace lane', LaneMode.replace, 30.0),
    ]) {
      test('does not jump under $name', () {
        final b = bench();
        final node = Node('card');
        final shift = b.engine.value(value);
        final el = b.engine.element(node, const {'x': 0, 'scale': 1})
          ..lane('over', mode: mode, weight: mode == LaneMode.add ? 1 : 0.5)
          ..run(
            onValue,
            (double n) => {'x': n, 'scale': 1 + n / 100},
            time: shift,
            lane: 'over',
          );
        b.clock.to(16);
        el.removeWith(
          easeTo,
          const EaseToParams(
            to: {'x': 130, 'scale': 0.2},
            ms: 300,
            ease: Eases.linear,
          ),
        );
        drive(b.clock, everyMs(17, 160));
        el.stay();
        drive(b.clock, everyMs(161, 200));
        const rest = {'x': 0.0, 'scale': 1.0};
        final times = everyMs(100, 200);
        expect(
          largestStep(track(b.writer, node, 'x', times, rest)),
          lessThan(0.5),
        );
        expect(
          largestStep(track(b.writer, node, 'scale', times, rest)),
          lessThan(0.005),
        );
      });
    }

    test('calls an exit off that has not begun, and nothing moves', () {
      final b = bench();
      final node = Node('card');
      final el = b.engine.element(node, _rest)
        ..run(easeTo, const EaseToParams(to: {'x': 40}, ms: 200))
        ..removeWith(easeTo, _out, at: 100);
      b.clock.to(50);
      expect(el.stay(), isTrue);
      drive(b.clock, everyMs(51, 600));
      expect(el.inspect().pose, {'x': 40.0, 'opacity': 1.0});
    });

    test('calls a plain remove off until the next frame', () {
      final b = looseBench();
      final node = Node('card');
      final el = b.engine.element(node, _rest);
      b.clock
        ..set(16)
        ..frame();
      el.remove();
      expect(el.stay(), isTrue);
      b.clock
        ..set(32)
        ..frame();
      expect(el.inspect().leaving, isFalse);
      expect(b.writer.detached, isEmpty);
    });

    test('says no once the element is gone, and yes when it never left', () {
      final b = bench();
      final el = b.engine.element(Node('card'), _rest);
      expect(el.stay(), isTrue);
      el.remove();
      b.clock.to(16);
      expect(el.stay(), isFalse);
    });

    test('can be called back again and again, and still leave', () {
      final b = bench();
      final node = Node('card');
      final el = b.engine.element(node, _rest);
      var time = 0.0;
      void go(double ms) {
        drive(b.clock, everyMs(time + 1, time + ms));
        time += ms;
      }

      for (var i = 0; i < 4; i += 1) {
        el.removeWith(easeTo, _out);
        go(90);
        el
          ..stay()
          ..springTo(_rest);
        go(40);
      }
      final xs = track(b.writer, node, 'x', everyMs(1, time), _rest);
      expect(largestStep(xs), lessThan(1.5));
      el.removeWith(easeTo, _out);
      go(400);
      expect(b.writer.detached.where((d) => !d.keep).map((d) => d.node), [
        node,
      ]);
    });

    test('puts the node back in place for the writer', () {
      final clock = ManualClock(0);
      final writer = _LogWriter();
      final engine = createEngine(clock: clock, writer: writer);
      final el = engine.element(Node('card'), _rest)..removeWith(easeTo, _out);
      clock.step(16);
      writer.log.clear();
      el.stay();
      expect(writer.log, ['keep', 'write']);
    });

    test('is recorded and replayed', () {
      final b = bench();
      final node = Node('card');
      final recording = record(b.engine);
      final el = b.engine.element(node, _rest);
      final times = everyMs(0, 500);
      drive(b.clock, times, {
        50: () => el.removeWith(easeTo, _out),
        200: () => el
          ..stay()
          ..springTo(_rest),
      });
      recording.stop();

      expect(recording.calls.whereType<StayCall<Node>>(), hasLength(1));
      final clock = ManualClock(0);
      final writer = CollectingWriter<Node>(clock);
      replay(recording.calls, clock: clock, writer: writer, times: times);
      for (final time in [150.0, 201.0, 260.0, 500.0]) {
        expect(writer.poseAt(node, time), b.writer.poseAt(node, time));
      }
    });

    test('is taken back by a rewind to before it', () {
      final b = bench(history: 1000);
      final el = b.engine.element(Node('card'), _rest)
        ..removeWith(easeTo, _out);
      drive(b.clock, everyMs(0, 150));
      el.stay();
      drive(b.clock, everyMs(151, 200));

      b.engine.rewindTo(100);
      expect(el.inspect().leaving, isTrue);
      expect(el.inspect().pose['x'], closeTo(100 / 3, 1e-6));

      b.engine.rewindTo(180);
      expect(el.inspect().leaving, isFalse);
      expect(el.inspect().pose['x'], closeTo(50, 0.5));
    });
  });

  test('a run on a leaving element is told once in debug builds', () {
    final said = <String>[];
    runZoned(
      () {
        final b = bench();
        final el = b.engine.element(Node('card'), _rest)
          ..removeWith(easeTo, _out);
        b.clock.to(50);
        el
          ..springTo(_rest)
          ..springTo(_rest);
        b.clock.to(1000);
        el.springTo(_rest);
      },
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => said.add(line),
      ),
    );
    expect(said, hasLength(1));
    expect(said.single, allOf(contains('Node(card)'), contains('stay()')));
  });
}
