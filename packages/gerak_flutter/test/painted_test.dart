// What is painted and built again when a node is written: only what shows another number.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

void main() {
  late WidgetWriter writer;
  late GerakNode node;
  setUp(() {
    writer = WidgetWriter();
    node = GerakNode(name: 'glass');
  });

  void write(Pose pose) => writer.write(node, pose);

  Widget page(Widget child) => Directionality(
    textDirection: TextDirection.ltr,
    child: RepaintBoundary(
      key: const ValueKey('page'),
      child: Center(child: child),
    ),
  );

  group('GerakNode.numbers', () {
    test('has the keys that are no place, turn, scale or opacity', () {
      write({'x': 4, 'rotateY': 2, 'scale': 2, 'opacity': 0.5, 'fill': 0.3});
      expect(node.numbers.value, {'fill': 0.3});
    });

    test('starts from the rest pose', () {
      final node = GerakNode(rest: {'opacity': 0, 'fill': 1});
      expect(node.numbers.value, {'fill': 1});
    });

    test('tells nobody when the node only moves or fades', () {
      var told = 0;
      node.numbers.addListener(() => told += 1);
      for (var i = 1; i <= 5; i += 1) {
        write({'x': i * 1.0, 'opacity': i / 5, 'fill': 0.0});
      }
      expect(told, 1, reason: 'fill came with the first of them');
      write({'x': 5, 'opacity': 1, 'fill': 0.1});
      expect(told, 2);
      write({'x': 5, 'opacity': 1});
      expect(told, 3, reason: 'a key that goes is a change too');
      expect(node.numbers.value, isEmpty);
    });
  });

  test('read gives the written number, or the one that changes nothing', () {
    write({'fill': 0.4});
    expect(node.read('fill'), 0.4);
    expect(node.read('x'), 0);
    expect(node.read('scale'), 1);
    expect(node.read('opacity'), 1);
  });

  testWidgets('a thing that only moves paints and builds nothing', (
    tester,
  ) async {
    var painted = 0;
    var built = 0;
    await tester.pumpWidget(
      page(
        Moved(
          node: node,
          repaintBoundary: true,
          child: Painted(
            node: node,
            size: const Size(40, 40),
            paint: (canvas, size, numbers) => painted += 1,
            child: Posed<double>(
              node: node,
              pick: (pose) => pose['fill'] ?? 0,
              builder: (context, fill, _) {
                built += 1;
                return SizedBox(height: 10 + fill);
              },
            ),
          ),
        ),
      ),
    );
    final around = RepaintTracker.of(
      tester.renderObject(find.byKey(const ValueKey('page'))),
    );
    painted = 0;
    built = 0;
    for (var i = 1; i <= 24; i += 1) {
      write({'x': i * 3.0, 'scale': 1 + i / 24, 'opacity': 0.5 + i / 48});
      await tester.pump(const Duration(milliseconds: 16));
      around.sample();
    }
    expect(around.repaints, 0, reason: 'the page round it');
    expect(painted, 0, reason: 'the glass');
    expect(built, 0);

    write({'x': 72, 'fill': 0.5});
    await tester.pump(const Duration(milliseconds: 16));
    around.sample();
    expect(around.repaints, 0);
    expect(painted, 1);
    expect(built, 1);
  });

  group('Painted', () {
    testWidgets('paints with the numbers as they are then', (tester) async {
      final seen = <double?>[];
      await tester.pumpWidget(
        page(
          Painted(
            node: node,
            size: const Size(40, 40),
            paint: (canvas, size, numbers) {
              expect(size, const Size(40, 40));
              seen.add(numbers['fill']);
            },
          ),
        ),
      );
      write({'fill': 0.5});
      await tester.pump();
      write({'fill': 0.5, 'x': 3});
      await tester.pump();
      write({'fill': 1});
      await tester.pump();
      expect(seen, [null, 0.5, 1]);
    });

    testWidgets('paints again for a new closure, a new node and repaint', (
      tester,
    ) async {
      final seen = <String>[];
      final tick = ValueNotifier(0);
      addTearDown(tick.dispose);
      Widget glass(String colour, GerakNode node) => page(
        Painted(
          node: node,
          repaint: tick,
          paint: (canvas, size, numbers) => seen.add('$colour $numbers'),
        ),
      );
      await tester.pumpWidget(glass('red', node));
      await tester.pumpWidget(glass('blue', node));
      tick.value += 1;
      await tester.pump();
      final other = GerakNode(rest: {'fill': 1});
      await tester.pumpWidget(glass('blue', other));
      write({'fill': 9});
      await tester.pump();
      expect(seen, ['red {}', 'blue {}', 'blue {}', 'blue {fill: 1.0}']);
    });
  });

  group('Posed', () {
    testWidgets('builds only when what it picks is another one', (
      tester,
    ) async {
      final built = <(bool, int)>[];
      await tester.pumpWidget(
        page(
          Posed(
            node: node,
            pick: (pose) =>
                ((pose['open'] ?? 0) > 0.5, (pose['count'] ?? 0).round()),
            builder: (context, picked, child) {
              built.add(picked);
              return child!;
            },
            child: const SizedBox(),
          ),
        ),
      );
      for (var i = 0; i <= 10; i += 1) {
        write({'x': i * 1.0, 'open': i / 10, 'count': i / 10});
        await tester.pump();
      }
      expect(built, [(false, 0), (false, 1), (true, 1)]);
    });

    testWidgets('follows a new pick and a new node', (tester) async {
      final built = <double>[];
      Widget posed(GerakNode node, String key) => page(
        Posed<double>(
          node: node,
          pick: (pose) => pose[key] ?? 0,
          builder: (context, value, _) {
            built.add(value);
            return const SizedBox();
          },
        ),
      );
      write({'a': 1, 'b': 2});
      await tester.pumpWidget(posed(node, 'a'));
      await tester.pumpWidget(posed(node, 'b'));
      final other = GerakNode(rest: {'b': 3});
      await tester.pumpWidget(posed(other, 'b'));
      write({'a': 1, 'b': 9});
      await tester.pump();
      writer.write(other, {'b': 4});
      await tester.pump();
      expect(built, [1, 2, 3, 4]);
    });
  });
}
