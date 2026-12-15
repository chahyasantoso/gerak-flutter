import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

const Pose rest = {'x': 0};
final ms = everyMs(0, 1500);

void main() {
  group(
    'E2: a run started or changed mid-motion keeps pose and speed continuous',
    () {
      test('three springs 80 ms apart show no pose step above 0.5 px and no speed step', () {
        final b = bench();
        final node = Node('spring');
        final el = b.engine.element(node, rest);
        el.run(glide, const GlideParams({'x': 60}));
        drive(b.clock, ms, {
          80: () => el.run(glide, const GlideParams({'x': -40})),
          160: () => el.run(glide, const GlideParams({'x': 80})),
        });
        final xs = track(b.writer, node, 'x', ms, rest);

        expect(xs.reduce(math.max), greaterThan(70));
        expect((xs[1500] - 80).abs(), lessThan(1));
        expect(largestStep(xs), lessThan(0.5));
        expect(largestSpeedStep(xs), lessThan(0.02));
      });

      test(
        'a change mid-ease shows no pose step above 0.5 px and no speed step',
        () {
          final b = bench();
          final node = Node('ease');
          final el = b.engine.element(node, rest);
          final run = el.run(slide, const SlideParams({'x': 100}, 400));
          drive(b.clock, ms, {
            200: () => run.change(const SlideParams({'x': 150}, 400)),
          });
          final xs = track(b.writer, node, 'x', ms, rest);

          expect(xs[200], greaterThan(30));
          expect(xs[600], closeTo(150, 5e-10));
          expect(largestStep(xs), lessThan(0.5));
          expect(largestSpeedStep(xs), lessThan(0.02));
        },
      );
    },
  );
}
