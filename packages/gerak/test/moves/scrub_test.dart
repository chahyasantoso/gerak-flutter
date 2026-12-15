import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/bench.dart' show Node;

final class Setup {
  final ManualClock clock;
  final CollectingWriter<Node> writer;
  final Element<Node> el;
  final Value value;
  final Node node;
  Setup(this.clock, this.writer, this.el, this.value, this.node);

  Pose? latest() {
    final hits = writer.writes.where((w) => identical(w.node, node)).toList();
    return hits.isEmpty ? null : hits.last.pose;
  }
}

Setup setup(Pose rest) {
  final clock = ManualClock(0);
  final writer = CollectingWriter<Node>(clock);
  final engine = createEngine(clock: clock, writer: writer);
  final node = Node('box');
  final el = engine.element(node, rest);
  final value = engine.value(0);
  return Setup(clock, writer, el, value, node);
}

void main() {
  group('scrub', () {
    test('scrub(easeTo) plays forward, past ms, back to 0, and to halfway without ending', () {
      final s = setup({'x': 0});
      s.el.run(
        scrub(easeTo, ms: 100),
        const EaseToParams(to: {'x': 100}, ms: 100, ease: Eases.linear),
        time: s.value,
      );

      s.clock.to(10);
      expect(s.latest()?['x'], equals(0));

      s.value.set(150);
      s.clock.to(20);
      expect(s.latest()?['x'], equals(100));

      s.value.set(0);
      s.clock.to(30);
      expect(s.latest()?['x'], equals(0));

      s.value.set(50);
      s.clock.to(40);
      expect(s.latest()?['x'], equals(50));
    });

    test('scrub(arc) plays forward, past ms, back to 0, and to halfway without ending', () {
      final s = setup({'x': 0, 'y': 0});
      s.el.run(
        scrub(arc, ms: 100),
        const ArcParams(to: {'x': 100, 'y': 0}, ms: 100, height: 40),
        time: s.value,
      );

      s.clock.to(10);
      expect(s.latest(), equals({'x': 0.0, 'y': 0.0}));

      s.value.set(150);
      s.clock.to(20);
      expect(s.latest(), equals({'x': 100.0, 'y': 0.0}));

      s.value.set(0);
      s.clock.to(30);
      expect(s.latest(), equals({'x': 0.0, 'y': 0.0}));

      s.value.set(50);
      s.clock.to(40);
      expect(s.latest()?['x'], closeTo(50, 5e-10));
      expect(s.latest()?['y'], closeTo(-40, 5e-10));
    });

    test(
      'without scrub, plain easeTo ends past ms and ignores later value sets',
      () {
        final s = setup({'x': 0});
        s.el.run(
          easeTo,
          const EaseToParams(to: {'x': 100}, ms: 100, ease: Eases.linear),
          time: s.value,
        );

        s.clock.to(10);
        expect(s.latest()?['x'], equals(0));

        s.value.set(150);
        s.clock.to(20);
        expect(s.latest()?['x'], equals(0));

        s.value.set(0);
        s.clock.to(30);
        expect(s.latest()?['x'], equals(0));

        s.value.set(50);
        s.clock.to(40);
        expect(s.latest()?['x'], equals(0));
      },
    );

    test(
      'throws RangeError when the inner move returns null inside [0, ms]',
      () {
        final s = setup({'x': 0});
        s.el.run(
          scrub(easeTo, ms: 200),
          const EaseToParams(to: {'x': 100}, ms: 100),
          time: s.value,
        );
        expect(() => s.value.set(150), throwsRangeError);
      },
    );

    test('refuses ms that is not above 0', () {
      expect(() => scrub(easeTo, ms: 0), throwsRangeError);
      expect(() => scrub(easeTo, ms: -5), throwsRangeError);
      expect(() => scrub(easeTo, ms: double.nan), throwsRangeError);
    });
  });
}
