import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

final class _ValueNode {
  final String key;
  const _ValueNode(this.key);

  @override
  bool operator ==(Object other) => other is _ValueNode && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

void main() {
  group('Element.lanes()', () {
    test(
      'returns lanes in stacking order with clamped weights and own poses',
      () {
        final b = bench();
        final weightSignal = b.engine.value(1.5);
        final el = b.engine.element(Node('card'), {'x': 0, 'y': 0});
        el.lane('over', mode: LaneMode.add, order: 2, weightBy: weightSignal);
        el.lane('under', mode: LaneMode.replace, order: -1, weight: -0.5);
        el.lane('fading', mode: LaneMode.add, order: 1, weight: 0.8);

        el.run(hold, const <String, double>{'x': 10});
        el.run(hold, const <String, double>{'x': 5}, lane: 'over');
        el.run(hold, const <String, double>{'y': 20}, lane: 'fading');
        el.release('fading', ms: 100);

        b.clock.to(50);

        final lanes = el.lanes();
        expect([
          for (final l in lanes) l.name,
        ], equals(['under', 'main', 'fading', 'over']));
        expect(lanes[0].mode, equals(LaneMode.replace));
        expect(lanes[0].order, equals(-1));
        expect(lanes[0].weight, equals(0.0)); // clamped from -0.5
        expect(lanes[0].pose, isEmpty);

        expect(lanes[1].name, equals('main'));
        expect(lanes[1].weight, equals(1.0));
        expect(lanes[1].pose, equals({'x': 10.0}));

        expect(lanes[2].name, equals('fading'));
        expect(lanes[2].weight, closeTo(0.4, 1e-6)); // 0.8 * 0.5 fade
        expect(lanes[2].pose, equals({'y': 20.0}));

        expect(lanes[3].name, equals('over'));
        expect(lanes[3].weight, equals(1.0)); // clamped from 1.5
        expect(lanes[3].pose, equals({'x': 5.0}));
        expect(lanes[3].toString(), contains('LaneInfo'));
      },
    );

    test('includes exit lane only when exit run is active', () {
      final b = bench();
      final el = b.engine.element(Node('card'), {'opacity': 1});
      b.clock.to(10);
      expect(el.lanes().any((l) => l.name.isEmpty), isFalse);

      el.removeWith(fade, 100.0);
      b.clock.to(60);

      final lanes = el.lanes();
      final exitLane = lanes.last;
      expect(exitLane.name, isEmpty);
      expect(exitLane.weight, equals(1.0));
      expect(exitLane.pose['opacity'], closeTo(0.5, 1e-6));

      // Once exit finishes and element detaches, lanes() is empty.
      b.clock.to(120);
      expect(el.lanes(), isEmpty);
    });
  });

  group('Element.speeds()', () {
    test('reports accurate speed for moving element and zero when resting', () {
      final b = bench();
      final el = b.engine.element(Node('card'), {'x': 0, 'y': 0});

      expect(el.speeds(), equals({'x': 0.0, 'y': 0.0}));

      // tick moves x by 0.5 units/ms = 500 units/s.
      el.run(tick, 0.5);
      b.clock.to(20);
      final movingSpeeds = el.speeds();
      expect(movingSpeeds['x'], closeTo(500.0, 1e-6));
      expect(movingSpeeds['y'], equals(0.0));

      // Spring motion has non-zero speed mid-flight and zero speed once settled.
      final elSpring = b.engine.element(Node('spring'), {'x': 0});
      elSpring.run(springTo, const SpringToParams(to: {'x': 200}));
      b.clock.to(60);
      expect(elSpring.speeds()['x']!, greaterThan(10.0));

      b.clock.to(2000);
      expect(elSpring.speeds()['x']!, closeTo(0.0, 1e-3));
    });

    test('never throws when sampling a derived element at or before the engine horizon', () {
      final b = looseBench();
      final leader = b.engine.element(Node('leader'), {'x': 0});
      leader.run(tick, 0.25); // 250 units/s
      final follower = b.engine.derive(Node('follower'), [
        leader,
      ], (poses) => {'x': (poses[0]['x'] ?? 0) * 2});

      b.clock.set(100);
      b.clock.frame();
      // Normal time (100 >= horizon 99): backward difference works.
      expect(follower.speeds()['x'], closeTo(500.0, 1e-6));

      // Clock at horizon (99): time - 1 = 98 < horizon (99),
      // exercising the RangeError fallback to forward 1 ms difference.
      b.clock.set(99);
      expect(() => follower.speeds(), returnsNormally);
      expect(follower.speeds()['x'], closeTo(500.0, 1e-6));

      // Clock before horizon (50): compose(now) itself hits RangeError,
      // exercising the 0.0 fallback.
      b.clock.set(50);
      expect(() => follower.speeds(), returnsNormally);
      expect(follower.speeds()['x'], equals(0.0));

      // Removed element returns empty speeds map.
      b.clock.set(100);
      follower.remove();
      b.clock.set(116);
      b.clock.frame();
      expect(follower.speeds(), isEmpty);
    });
  });

  group('Element.inspect(), Engine.inspectAll() and Engine.inspectNode()', () {
    test('inspect() captures full live element state including awake and leaving', () {
      final b = bench();
      final node = Node('card');
      final el = b.engine.element(node, {'x': 0, 'opacity': 1});
      el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 100));

      b.clock.to(50);
      final mid = el.inspect();
      expect(mid.id, equals(el.id));
      expect(mid.node, same(node));
      expect(mid.pose['x']!, greaterThan(0));
      expect(mid.pose['x']!, lessThan(100));
      expect(mid.speeds['x']!, greaterThan(0));
      expect(mid.lanes, hasLength(1));
      expect(mid.runs, hasLength(1));
      expect(mid.runs.single.move, equals('easeTo'));
      expect(mid.runs.single.state, equals(RunStatus.running));
      expect(mid.awake, isTrue);
      expect(mid.leaving, isFalse);
      expect(mid.toString(), contains('ElementInspection'));

      // Let motion settle so element sleeps.
      b.clock.to(150);
      b.clock.to(166);
      final asleep = el.inspect();
      expect(asleep.awake, isFalse);
      expect(asleep.leaving, isFalse);
      expect(asleep.pose['x'], closeTo(100.0, 1e-6));

      // Start exit animation so leaving becomes true.
      el.removeWith(fade, 100.0);
      b.clock.to(200);
      final exiting = el.inspect();
      expect(exiting.leaving, isTrue);
      expect(exiting.awake, isTrue);
      expect(exiting.lanes.any((l) => l.name.isEmpty), isTrue);

      // Once detached, inspect still returns a safe snapshot without throwing.
      b.clock.to(320);
      final gone = el.inspect();
      expect(gone.awake, isFalse);
      expect(gone.leaving, isTrue);
      expect(gone.lanes, isEmpty);
      expect(gone.runs, isEmpty);
    });

    test('inspectAll() and inspectNode() return live elements and match by identity or equality', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<_ValueNode>(clock);
      final engine = createEngine<_ValueNode>(clock: clock, writer: writer);
      final InspectableEngine inspectable = engine;

      const nodeA = _ValueNode('alpha');
      const nodeB = _ValueNode('beta');
      final elA = engine.element(nodeA, {'x': 10});
      final elB = engine.element(nodeB, {'x': 20});

      clock.to(16);
      final all = engine.inspectAll();
      expect(all, hasLength(2));
      expect({for (final e in all) e.id}, equals({elA.id, elB.id}));

      // Match by identity and by value equality.
      final byIdentity = engine.inspectNode(nodeA);
      expect(byIdentity?.id, equals(elA.id));
      expect(byIdentity?.pose['x'], equals(10));

      final byEquality = inspectable.inspectNode(const _ValueNode('beta'));
      expect(byEquality?.id, equals(elB.id));
      expect(byEquality?.pose['x'], equals(20));

      expect(engine.inspectNode(const _ValueNode('missing')), isNull);
      expect(engine.inspectNode('wrong-type'), isNull);

      elA.remove();
      clock.to(32);
      expect(engine.inspectAll(), hasLength(1));
      expect(engine.inspectNode(nodeA), isNull);
    });
  });
}
