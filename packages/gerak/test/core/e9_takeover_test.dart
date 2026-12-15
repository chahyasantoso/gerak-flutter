import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

const Pose rest = {'x': 0, 'y': 0};

void main() {
  group("E9: a new run takes over only its properties, from its own lane's pose and speed", () {
    test("an x-only spring started mid-arc leaves the arc's y unchanged", () {
      final b = bench();
      final node = Node('cookie');
      final plain = Node('arc-only');
      final el = b.engine.element(node, rest);
      final reference = b.engine.element(plain, rest);
      const arc = TossParams(vx: 40, vy: -150, g: 300, ms: 1000);
      el.run(toss, arc);
      reference.run(toss, arc);
      final ms = everyMs(0, 1200);
      drive(b.clock, ms, {
        200: () => el.run(glide, const GlideParams({'x': -30})),
      });

      expect(read(b.writer, plain, 'y', 600, rest).abs(), greaterThan(20));
      expect(
        (read(b.writer, node, 'x', 600, rest) -
                read(b.writer, plain, 'x', 600, rest))
            .abs(),
        greaterThan(5),
      );
      for (final time in ms.where((t) => t % 10 == 0)) {
        expect(
          read(b.writer, node, 'y', time, rest),
          equals(read(b.writer, plain, 'y', time, rest)),
        );
      }
    });

    test('takeover is for good, and a property a change no longer returns stays where it was', () {
      final b = bench();
      final node = Node('taken');
      final el = b.engine.element(node, rest);
      const Pose both = {'x': 40, 'y': 60};
      final older = el.run(hold, const <String, double>{'x': 10, 'y': 5});
      final newer = el.run(hold, both, at: 100);
      drive(b.clock, everyMs(0, 400), {
        200: () => newer.change(const {'y': 70}),
        300: () => older.change(const {'x': 90, 'y': 90}),
      });

      expect(read(b.writer, node, 'x', 99, rest), equals(10));
      expect(read(b.writer, node, 'x', 150, rest), equals(40));
      expect(read(b.writer, node, 'x', 250, rest), equals(40));
      expect(read(b.writer, node, 'y', 250, rest), equals(70));
      expect(read(b.writer, node, 'x', 400, rest), equals(40));
      expect(read(b.writer, node, 'y', 400, rest), equals(70));
    });

    test(
      "a main re-target during a wobble shows no step of the wobble's size",
      () {
        final b = bench();
        final node = Node('wobbling');
        final plain = Node('main-only');
        final el = b.engine.element(node, rest);
        final reference = b.engine.element(plain, rest);
        el.lane('wobble', mode: LaneMode.add);
        el.run(glide, const GlideParams({'x': 40}));
        reference.run(glide, const GlideParams({'x': 40}));
        final ms = everyMs(0, 600);
        drive(b.clock, ms, {
          200: () => el.run(shake, const ShakeParams(15, 400), lane: 'wobble'),
          300: () {
            el.run(glide, const GlideParams({'x': -20}));
            reference.run(glide, const GlideParams({'x': -20}));
          },
        });

        expect(
          read(b.writer, node, 'x', 300, rest) -
              read(b.writer, plain, 'x', 300, rest),
          greaterThan(10),
        );
        expect(
          largestStep(track(b.writer, node, 'x', ms, rest)),
          lessThan(0.5),
        );
      },
    );
  });
}
