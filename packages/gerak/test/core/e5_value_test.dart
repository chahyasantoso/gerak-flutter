import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart' show SpringToParams, springTo;
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

const Pose rest = {'x': 0};

void main() {
  group("E5: a run on a value follows the value's set calls", () {
    test('a move on an engine value reads the set numbers in order', () {
      final b = bench();
      final node = Node('scrubbed');
      final scroll = b.engine.value(0);
      b.engine.element(node, rest).run(follow, 1000.0, time: scroll);
      final seen = <double>[];
      for (final n in [10.0, 25.0, 5.0]) {
        scroll.set(n);
        b.clock.step(16);
        seen.add(read(b.writer, node, 'x', b.clock.now(), rest));
      }

      expect(seen, equals([10, 25, 5]));
    });

    test('ends at the set that makes the move return null, resting at the number before', () {
      final b = bench();
      final node = Node('scrub-end');
      final scroll = b.engine.value(0);
      b.engine.element(node, rest).run(follow, 50.0, time: scroll);
      final seen = <double>[];
      for (final n in [20.0, 100.0, 30.0]) {
        scroll.set(n);
        b.clock.step(16);
        seen.add(read(b.writer, node, 'x', b.clock.now(), rest));
      }

      expect(seen, equals([20, 20, 20]));
      expect(b.clock.pending(), false);
    });

    test('ends the same way whether or not a frame falls between the sets', () {
      double settle(List<double> frameTimes) {
        final b = looseBench();
        final node = Node('scrub-frames');
        final scroll = b.engine.value(0);
        b.engine.element(node, rest).run(follow, 50.0, time: scroll);
        driveLoose(b.clock, frameTimes, {
          10: () => scroll.set(20),
          12: () => scroll.set(100),
          14: () => scroll.set(30),
        });
        return read(b.writer, node, 'x', 32, rest);
      }

      expect(settle([16, 32]), 20);
      expect(settle([13, 16, 32]), 20);
    });

    test('a run on a value already past its end rests at once and lets the loop sleep', () {
      for (final at in [0.0, 100.0]) {
        final b = bench();
        final node = Node('past-$at');
        final scroll = b.engine.value(100);
        b.engine.element(node, rest).run(follow, 50.0, time: scroll, at: at);
        drive(b.clock, everyMs(0, 50), {50: () => scroll.set(120)});
        drive(b.clock, everyMs(51, 300));

        expect(b.clock.pending(), false);
        expect(read(b.writer, node, 'x', 300, rest), 0);
      }
    });

    test('a set wakes a sleeping loop', () {
      final b = bench();
      final node = Node('settled');
      final v = b.engine.value(0);
      b.engine.element(node, rest).run(slide, const SlideParams({'x': 10}, 50));
      drive(b.clock, everyMs(0, 200));

      expect(read(b.writer, node, 'x', 200, rest), 10);
      expect(b.clock.pending(), false);
      v.set(3);
      expect(b.clock.pending(), true);
    });

    test('lets the loop sleep after writing a non-ending value run, and wakes on set', () {
      final b = bench();
      final node = Node('sleep-value');
      final scroll = b.engine.value(0);
      b.engine.element(node, rest).run(follow, 1000.0, time: scroll);

      b.clock.step(16);
      expect(read(b.writer, node, 'x', 16, rest), 0);
      expect(b.clock.pending(), false);

      scroll.set(25);
      expect(b.clock.pending(), true);
      b.clock.step(16);
      expect(read(b.writer, node, 'x', 32, rest), 25);
      expect(b.clock.pending(), false);
    });

    test(
      'keeps the loop awake until a future value run starts, then sleeps',
      () {
        final b = bench();
        final node = Node('future-value');
        final scroll = b.engine.value(30);
        b.engine.element(node, rest).run(follow, 1000.0, time: scroll, at: 100);

        b.clock.to(50);
        expect(read(b.writer, node, 'x', 50, rest), 0);
        expect(b.clock.pending(), true);

        b.clock.to(100);
        expect(read(b.writer, node, 'x', 100, rest), 30);
        expect(b.clock.pending(), false);
      },
    );

    test(
      "keeps the loop awake while a value run's lane fades out, then sleeps",
      () {
        final b = bench();
        final node = Node('release-value');
        final scroll = b.engine.value(40);
        final el = b.engine.element(node, rest);
        el.lane('scrub', mode: LaneMode.replace, order: 1);
        el.run(follow, 1000.0, lane: 'scrub', time: scroll);

        b.clock.to(16);
        expect(read(b.writer, node, 'x', 16, rest), 40);
        expect(b.clock.pending(), false);

        el.release('scrub', ms: 100);
        expect(b.clock.pending(), true);
        b.clock.to(66);
        expect(read(b.writer, node, 'x', 66, rest), closeTo(20, 0.5e-5));
        expect(b.clock.pending(), true);

        b.clock.to(116);
        expect(read(b.writer, node, 'x', 116, rest), 0);
        expect(b.clock.pending(), false);
      },
    );
  });

  group(
    'E41: a set that ends a value run, at the time a run above it starts',
    () {
      test(
        "starts the run above from the ended run's rest in either order",
        () {
          // The value climbs 3200 units a second, so a start sampled from the unended run would carry a spike.
          List<double> frames(bool? setFirst) {
            final b = bench();
            final node = Node('lifted');
            final scroll = b.engine.value(0);
            final element = b.engine.element(
              node,
              setFirst == null ? const {'x': 45} : rest,
            );
            if (setFirst != null) {
              element.run(follow, 50.0, time: scroll);
              scroll.set(20);
            }
            b.clock.step(8);
            if (setFirst != null) scroll.set(45);
            b.clock.set(10);
            void lift() {
              element.lane('top', mode: LaneMode.replace, order: 1);
              element.run(
                springTo,
                const SpringToParams(to: {'x': 200}),
                lane: 'top',
              );
            }

            if (setFirst == true) scroll.set(52);
            lift();
            if (setFirst == false) scroll.set(52);
            b.clock.to(10);
            b.clock.step(16);
            b.clock.step(16);
            return [
              for (final time in [10.0, 26.0, 42.0])
                read(b.writer, node, 'x', time, rest),
            ];
          }

          final atRest = frames(null);
          expect(atRest[0], 45);
          expect(frames(true), equals(atRest));
          expect(frames(false), equals(atRest));
        },
      );
    },
  );
}
