import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

void main() {
  group('a long-lived element keeps a bounded cost per frame', () {
    test('hours of hover in and out and of re-targets do not grow the work a frame does', () {
      final b = bench();
      final node = Node('busy');
      final el = b.engine.element(node, {'x': 0, 'y': 0});
      el.lane('hover', mode: LaneMode.replace, order: 1);
      var calls = 0;
      final counted = Move<GlideParams>((t, start, params, world) {
        calls += 1;
        return glide(t, start, params, world);
      });
      final perFrame = <int>[];
      for (var round = 0; round < 400; round += 1) {
        el.run(counted, GlideParams({'x': (round % 7).toDouble()}));
        el.run(counted, const GlideParams({'y': 10}), lane: 'hover');
        for (var f = 0; f < 8; f += 1) {
          b.clock.step(16);
        }
        el.release('hover', ms: 60);
        for (var f = 0; f < 8; f += 1) {
          calls = 0;
          b.clock.step(16);
          perFrame.add(calls);
        }
      }
      final early = perFrame.sublist(8, 80).reduce(math.max);
      final late = perFrame.sublist(perFrame.length - 80).reduce(math.max);

      expect(early, greaterThan(0));
      expect(late, lessThanOrEqualTo(early));
    });
  });
}
