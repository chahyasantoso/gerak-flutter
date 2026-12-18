import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

const Pose rest = {'x': 0, 'y': 0, 'opacity': 1};
final ms = everyMs(0, 50);

void main() {
  group('E3: lanes compose by order, replace lanes by weight, add lanes by one table', () {
    test("an add lane adds to main's x", () {
      final b = bench();
      final node = Node('wobbled');
      final el = b.engine.element(node, rest);
      el.lane('wobble', mode: LaneMode.add);
      el.run(hold, <String, double>{'x': 100});
      el.run(hold, <String, double>{'x': 7}, lane: 'wobble');
      drive(b.clock, ms);

      expect(read(b.writer, node, 'x', 50, rest), 107);
    });

    test('an add lane multiplies opacity', () {
      final b = bench();
      final node = Node('faded');
      final el = b.engine.element(node, rest);
      el.lane('fade', mode: LaneMode.add);
      el.run(hold, <String, double>{'opacity': 0.8});
      el.run(hold, <String, double>{'opacity': 0.5}, lane: 'fade');
      drive(b.clock, ms);

      expect(read(b.writer, node, 'opacity', 50, rest), closeTo(0.4, 5e-13));
    });

    test(
      'an add lane multiplies visible, which is 1 where no pose gives it',
      () {
        final b = bench();
        final node = Node('hidden');
        final el = b.engine.element(node, rest);
        el.lane('hide', mode: LaneMode.add);
        el.run(hold, <String, double>{'visible': 0}, lane: 'hide');
        drive(b.clock, ms);

        expect(identity('visible'), 1);
        expect(read(b.writer, node, 'visible', 50, rest), 0);
      },
    );

    test('an add lane multiplies scale, scaleX, scaleY and scaleZ, over the rest pose where main writes none', () {
      final b = bench();
      final node = Node('pulsed');
      const Pose rest = {'scale': 2, 'scaleX': 1, 'scaleY': 1, 'scaleZ': 2};
      final el = b.engine.element(node, rest);
      el.lane('pulse', mode: LaneMode.add);
      el.run(hold, <String, double>{'scaleX': 3});
      el.run(hold, <String, double>{
        'scale': 1.5,
        'scaleX': 0.5,
        'scaleY': 4,
        'scaleZ': 0.5,
      }, lane: 'pulse');
      drive(b.clock, ms);

      expect(read(b.writer, node, 'scale', 50, rest), 3);
      expect(read(b.writer, node, 'scaleX', 50, rest), 1.5);
      expect(read(b.writer, node, 'scaleY', 50, rest), 4);
      expect(read(b.writer, node, 'scaleZ', 50, rest), 1);
    });

    test('a replace lane at weight 0.3 goes 30% of the way, and what it does not write shows through', () {
      final b = bench();
      final node = Node('walked');
      final el = b.engine.element(node, rest);
      el.lane('walk', mode: LaneMode.replace, order: 1, weight: 0.3);
      el.run(hold, <String, double>{'x': 100, 'y': 20});
      el.run(hold, <String, double>{'x': 200}, lane: 'walk');
      drive(b.clock, ms);

      expect(read(b.writer, node, 'x', 50, rest), closeTo(130, 5e-10));
      expect(read(b.writer, node, 'y', 50, rest), 20);
    });

    test("a replace lane's weight can be an engine value", () {
      final b = bench();
      final node = Node('weighed');
      final el = b.engine.element(node, rest);
      final weight = b.engine.value(0.3);
      el.lane('walk', mode: LaneMode.replace, order: 1, weightBy: weight);
      el.run(hold, <String, double>{'x': 100});
      el.run(hold, <String, double>{'x': 200}, lane: 'walk');
      drive(b.clock, ms, {30: () => weight.set(0.6)});

      expect(read(b.writer, node, 'x', 29, rest), closeTo(130, 5e-10));
      expect(read(b.writer, node, 'x', 50, rest), closeTo(160, 5e-10));
    });

    test('order decides which lane composes over which', () {
      final below = bench();
      final addFirst = Node('add-first');
      final a = below.engine.element(addFirst, rest);
      a.lane('wobble', mode: LaneMode.add, order: 1);
      a.lane('walk', mode: LaneMode.replace, order: 2);
      a.run(hold, <String, double>{'x': 100});
      a.run(hold, <String, double>{'x': 7}, lane: 'wobble');
      a.run(hold, <String, double>{'x': 200}, lane: 'walk');
      drive(below.clock, ms);

      final above = bench();
      final addLast = Node('add-last');
      final c = above.engine.element(addLast, rest);
      c.lane('walk', mode: LaneMode.replace, order: 1);
      c.lane('wobble', mode: LaneMode.add, order: 2);
      c.run(hold, <String, double>{'x': 100});
      c.run(hold, <String, double>{'x': 7}, lane: 'wobble');
      c.run(hold, <String, double>{'x': 200}, lane: 'walk');
      drive(above.clock, ms);

      expect(read(below.writer, addFirst, 'x', 50, rest), 200);
      expect(read(above.writer, addLast, 'x', 50, rest), 207);
    });
  });
}
