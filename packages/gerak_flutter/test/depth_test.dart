import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

Moved card(GerakNode node) => Moved(
  key: ObjectKey(node),
  node: node,
  child: const SizedBox(width: 20, height: 20),
);

/// The node names in the order the Stack paints them.
List<String> painted(WidgetTester tester) => [
  for (final moved in tester.widgetList<Moved>(find.byType(Moved)))
    moved.node.name,
];

void main() {
  test('orders far to near, keeping ties and missing depth at 0 in place', () {
    final a = GerakNode(name: 'a');
    final b = GerakNode(name: 'b');
    final c = GerakNode(name: 'c');
    final d = GerakNode(name: 'd');
    final engine = createEngine(clock: ManualClock(), writer: WidgetWriter());
    engine.element(a, const {'depth': 10});
    engine.element(b, const {'depth': -50});
    engine.element(c, const {'x': 4});
    engine.element(d, const {'depth': 0});
    expect(
      DepthStack.byDepth([card(a), card(b), card(c), card(d)])
          .map((m) => m.node.name),
      ['b', 'c', 'd', 'a'],
    );
  });

  testWidgets('re-orders when a depth changes, keeping each child\'s state', (
    tester,
  ) async {
    final front = GerakNode(name: 'front');
    final back = GerakNode(name: 'back');
    final clock = ManualClock();
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    final frontEl = engine.element(front, const {'depth': 100});
    engine.element(back, const {'depth': -100});

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: DepthStack(children: [card(front), card(back)]),
      ),
    );
    expect(painted(tester), ['back', 'front']);
    final element = tester.element(find.byKey(ObjectKey(front)));

    frontEl.run(easeTo, const EaseToParams(to: {'depth': -200}, ms: 100));
    clock.step(200);
    await tester.pump();
    expect(painted(tester), ['front', 'back']);
    expect(tester.element(find.byKey(ObjectKey(front))), same(element));
  });

  testWidgets('Perspective makes a nearer card larger on screen', (
    tester,
  ) async {
    final near = GerakNode(name: 'near');
    final far = GerakNode(name: 'far');
    final engine = createEngine(clock: ManualClock(), writer: WidgetWriter());
    engine.element(near, const {'x': -100, 'depth': 200});
    engine.element(far, const {'x': 100, 'depth': -200});
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 400,
            height: 400,
            child: Perspective(
              child: DepthStack(children: [card(near), card(far)]),
            ),
          ),
        ),
      ),
    );
    Size drawn(GerakNode node) {
      final box = tester.renderObject<RenderBox>(
        find.descendant(
          of: find.byKey(ObjectKey(node)),
          matching: find.byType(SizedBox),
        ),
      );
      final topLeft = box.localToGlobal(Offset.zero);
      final bottomRight = box.localToGlobal(box.size.bottomRight(Offset.zero));
      return Size(bottomRight.dx - topLeft.dx, bottomRight.dy - topLeft.dy);
    }

    expect(drawn(near).width, greaterThan(20));
    expect(drawn(far).width, lessThan(20));
  });
}
