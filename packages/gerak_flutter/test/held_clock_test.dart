import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

void main() {
  testWidgets('steps an engine pose by pose on forward', (tester) async {
    final held = HeldClock();
    addTearDown(held.stop);
    final engine = createEngine(clock: held, writer: WidgetWriter());
    addTearDown(engine.dispose);
    final node = GerakNode(name: 'box');

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Moved(node: node, child: const SizedBox.square(dimension: 20)),
      ),
    );

    final move = Move<Object?>(
      (t, _, _, _) => t > 100 ? null : {'x': t},
      name: 'slide',
    );
    engine.element(node, const {'x': 0}).run(move, null);

    expect(held.now(), 0);
    expect(node.pose['x'] ?? 0, 0);

    final f1 = held.forward(25);
    await tester.pump();
    await f1;
    expect(held.now(), 25);
    expect(node.pose['x'], closeTo(25, 1e-6));

    final f2 = held.forward(25);
    await tester.pump();
    await f2;
    expect(held.now(), 50);
    expect(node.pose['x'], closeTo(50, 1e-6));

    final f3 = held.forward(50);
    await tester.pump();
    await f3;
    expect(held.now(), 100);
    expect(node.pose['x'], closeTo(100, 1e-6));
  });

  testWidgets('starts at a given time', (tester) async {
    final held = HeldClock(start: 250);
    addTearDown(held.stop);
    expect(held.now(), 250);

    final done = held.forward(16);
    await tester.pump();
    await done;
    expect(held.now(), 266);
  });

  testWidgets('nothing moves without forward even when Flutter draws frames', (
    tester,
  ) async {
    final held = HeldClock();
    addTearDown(held.stop);
    final engine = createEngine(clock: held, writer: WidgetWriter());
    addTearDown(engine.dispose);
    final node = GerakNode(name: 'still');

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Moved(node: node, child: const SizedBox.square(dimension: 20)),
      ),
    );

    engine
        .element(node, const {'x': 0})
        .run(springTo, const SpringToParams(to: {'x': 100}));

    // Pump several frames with time passing on the test binding, without calling forward.
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 100));

    expect(held.now(), 0);
    expect(node.pose['x'] ?? 0, 0);

    // Now step forward once: motion advances to that exact held time.
    final done = held.forward(50);
    await tester.pump();
    await done;
    expect(held.now(), 50);
    expect(node.pose['x'], greaterThan(0));
  });

  testWidgets('drives several engines on one clock in lockstep', (
    tester,
  ) async {
    final held = HeldClock();
    addTearDown(held.stop);
    final engineA = createEngine(clock: held, writer: WidgetWriter());
    final engineB = createEngine(clock: held, writer: WidgetWriter());
    addTearDown(engineA.dispose);
    addTearDown(engineB.dispose);

    final nodeA = GerakNode(name: 'a');
    final nodeB = GerakNode(name: 'b');

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Moved(node: nodeA, child: const SizedBox.square(dimension: 10)),
            Moved(node: nodeB, child: const SizedBox.square(dimension: 10)),
          ],
        ),
      ),
    );

    final linear = Move<double>(
      (t, _, factor, _) => t > 100 ? null : {'x': t * factor},
    );
    engineA.element(nodeA, const {'x': 0}).run(linear, 1.0);
    engineB.element(nodeB, const {'x': 0}).run(linear, 2.0);

    final done = held.forward(40);
    await tester.pump();
    await done;

    expect(nodeA.pose['x'], closeTo(40, 1e-6));
    expect(nodeB.pose['x'], closeTo(80, 1e-6));
  });

  testWidgets('stop cancels pending ticks and ignores further forwards', (
    tester,
  ) async {
    final held = HeldClock();
    final engine = createEngine(clock: held, writer: WidgetWriter());
    addTearDown(engine.dispose);
    final node = GerakNode(name: 'stopped');

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Moved(node: node, child: const SizedBox.square(dimension: 10)),
      ),
    );

    engine
        .element(node, const {'x': 0})
        .run(Move<Object?>((t, _, _, _) => t > 200 ? null : {'x': t}), null);

    final f1 = held.forward(20);
    await tester.pump();
    await f1;
    expect(node.pose['x'], closeTo(20, 1e-6));

    held.stop();
    expect(held.stopped, isTrue);

    await held.forward(50);
    await tester.pump();
    expect(held.now(), 20);
    expect(node.pose['x'], closeTo(20, 1e-6));
  });

  testWidgets('asked for in the middle of a frame, it waits for the next one', (
    tester,
  ) async {
    final held = HeldClock();
    addTearDown(held.stop);
    var drawn = false;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          held.forward(10).then((_) => drawn = true);
          return const SizedBox();
        },
      ),
    );
    await tester.idle();
    expect(drawn, isFalse);
    await tester.pump();
    expect(drawn, isTrue);
  });

  testWidgets('who waits for a frame waits no longer once it is stopped', (
    tester,
  ) async {
    final held = HeldClock();
    final waiting = held.forward(10);
    held.stop();
    await waiting;
  });

  test('rejects negative forward step', () {
    final held = HeldClock();
    addTearDown(held.stop);
    expect(() => held.forward(-1), throwsArgumentError);
  });
}
