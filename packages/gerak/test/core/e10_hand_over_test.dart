import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

const Pose rest = {'x': 0, 'y': 0};
final ms = everyMs(0, 1100);

void main() {
  group('E10: a replace lane takes over from where the element is and hands back with no jump', () {
    test("a hover's first run starts at the pose below it, and its release ends showing main exactly", () {
      final b = bench();
      final node = Node('hovered');
      final plain = Node('main-only');
      final el = b.engine.element(node, rest);
      final reference = b.engine.element(plain, rest);
      el.lane('hover', mode: LaneMode.replace, order: 2);
      el.run(glide, const GlideParams({'x': 40}));
      reference.run(glide, const GlideParams({'x': 40}));

      final starts = <Start>[];
      final watched = Move<GlideParams>((t, start, params, world) {
        if (t == 0) starts.add(start);
        return glide(t, start, params, world);
      });
      drive(b.clock, ms, {
        200: () => el.run(watched, const GlideParams({'x': 80}), lane: 'hover'),
        600: () => el.release('hover', ms: 200),
      });

      final atHover = starts.where((start) => start.at == 200).toList();
      expect(atHover.length, greaterThan(0));
      final below = read(b.writer, plain, 'x', 200, rest);
      expect(below, greaterThan(10));
      for (final start in atHover) {
        expect(start.pose['x'], closeTo(below, 5e-10));
      }

      final shown = track(b.writer, node, 'x', ms, rest);
      expect(
        (read(b.writer, node, 'x', 500, rest) -
                read(b.writer, plain, 'x', 500, rest))
            .abs(),
        greaterThan(20),
      );
      expect(largestStep(shown), lessThan(0.5));
      expect(b.writer.poseAt(node, 850), equals(b.writer.poseAt(plain, 850)));
      expect(b.writer.poseAt(node, 1100), equals(b.writer.poseAt(plain, 1100)));
    });

    test('a run started on the ms its lane empties starts from below, with no jump and no speed', () {
      for (final ms in [200.0, 0.0]) {
        final b = bench();
        final node = Node('emptied-$ms');
        final el = b.engine.element(node, rest);
        el.lane('hover', mode: LaneMode.replace, order: 2);
        el.run(hold, <String, double>{'x': 50}, lane: 'hover');
        final empties = 100 + ms;
        final times = everyMs(0, 1200);
        drive(b.clock, times, {
          100: () => el.release('hover', ms: ms),
          empties: () =>
              el.run(glide, const GlideParams({'x': 80}), lane: 'hover'),
        });
        final shown = track(b.writer, node, 'x', times, rest);

        expect(read(b.writer, node, 'x', 99, rest), 50);
        expect(read(b.writer, node, 'x', 1200, rest), greaterThan(75));
        expect(largestStep(shown.sublist(empties.toInt() + 1)), lessThan(0.5));
      }
    });

    test("a run started during the release's fade brings the lane back with no jump", () {
      final b = bench();
      final node = Node('re-hovered');
      final plain = Node('main-only');
      final el = b.engine.element(node, rest);
      final reference = b.engine.element(plain, rest);
      el.lane('hover', mode: LaneMode.replace, order: 2);
      el.run(glide, const GlideParams({'x': 40}));
      reference.run(glide, const GlideParams({'x': 40}));
      final ms = everyMs(0, 2000);
      drive(b.clock, ms, {
        200: () => el.run(glide, const GlideParams({'x': 80}), lane: 'hover'),
        600: () => el.release('hover', ms: 200),
        700: () => el.run(glide, const GlideParams({'x': 70}), lane: 'hover'),
      });

      expect(largestStep(track(b.writer, node, 'x', ms, rest)), lessThan(0.5));
      expect(read(b.writer, node, 'x', 2000, rest), closeTo(70, 0.05));
      expect(
        read(b.writer, node, 'x', 2000, rest) -
            read(b.writer, plain, 'x', 2000, rest),
        greaterThan(20),
      );
    });

    test('holds a scheduled release until `at`, keeps the loop awake, fades smoothly, then sleeps', () {
      final b = bench();
      final node = Node('scheduled-release');
      final el = b.engine.element(node, rest);
      el.lane('hover', mode: LaneMode.replace, order: 2);
      el.run(slide, const SlideParams({'x': 40}, 100));
      el.run(slide, const SlideParams({'x': 80}, 100), lane: 'hover');
      el.release('hover', ms: 200, at: 500);

      drive(b.clock, everyMs(0, 250));
      expect(read(b.writer, node, 'x', 250, rest), 80);
      expect(b.clock.pending(), isTrue);

      drive(b.clock, everyMs(251, 900));
      expect(read(b.writer, node, 'x', 500, rest), 80);
      expect(read(b.writer, node, 'x', 600, rest), closeTo(60, 5e-6));
      expect(read(b.writer, node, 'x', 700, rest), 40);
      expect(read(b.writer, node, 'x', 900, rest), 40);
      expect(b.clock.pending(), isFalse);
      expect(
        largestStep(track(b.writer, node, 'x', everyMs(490, 900), rest)),
        lessThan(0.5),
      );
    });

    test('empties at `at` when ms is 0 and sleeps afterward', () {
      final b = bench();
      final node = Node('instant-scheduled');
      final el = b.engine.element(node, rest);
      el.lane('hover', mode: LaneMode.replace, order: 2);
      el.run(hold, <String, double>{'x': 50}, lane: 'hover');
      el.release('hover', ms: 0, at: 300);

      drive(b.clock, everyMs(0, 299));
      expect(read(b.writer, node, 'x', 299, rest), 50);
      expect(b.clock.pending(), isTrue);

      drive(b.clock, everyMs(300, 400));
      expect(read(b.writer, node, 'x', 300, rest), 0);
      expect(b.clock.pending(), isFalse);
    });

    test('clamps a past `at` to now instead of fading retroactively', () {
      final b = bench();
      final node = Node('past-release');
      b.clock.to(200);
      final el = b.engine.element(node, rest);
      el.lane('hover', mode: LaneMode.replace, order: 2);
      el.run(hold, <String, double>{'x': 50}, lane: 'hover');
      el.release('hover', ms: 200, at: 50);

      drive(b.clock, everyMs(201, 500));
      expect(read(b.writer, node, 'x', 300, rest), closeTo(25, 5e-6));
      expect(read(b.writer, node, 'x', 400, rest), 0);
      expect(b.clock.pending(), isFalse);
    });
  });
}
