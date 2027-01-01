import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

/// A tile that remembers a number, to see whether its state lives on.
class _Tile extends StatefulWidget {
  const _Tile(this.id);

  final String id;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  int count = 0;

  @override
  Widget build(BuildContext context) => const SizedBox(width: 120, height: 40);
}

void _enter(GerakElement<Object?> element, PresenceCue _) =>
    element.springTo({'x': 0, 'opacity': 1});

void _exit(GerakElement<Object?> element, PresenceCue _) => element.removeWith(
  easeTo,
  const EaseToParams(to: {'x': 90, 'opacity': 0}, ms: 300, ease: Eases.linear),
);

typedef _Build = Widget Function(
  Engine<Object?> engine,
  List<String> items,
  _OnNode onNode,
);
typedef _OnNode = void Function(String id, GerakNode node);

Widget _column(Engine<Object?> engine, List<String> items, _OnNode onNode) =>
    GerakPresence<String>(
      engine: engine,
      items: items,
      itemKey: (id) => id,
      enter: _enter,
      exit: _exit,
      builder: (_, id, node) {
        onNode(id, node);
        return _Tile(id);
      },
      layout: (children) =>
          Column(mainAxisSize: MainAxisSize.min, children: children),
    );

Widget _sliver(Engine<Object?> engine, List<String> items, _OnNode onNode) =>
    SizedBox(
      width: 200,
      height: 200,
      child: CustomScrollView(
        slivers: [
          SliverGerakPresence<String>(
            engine: engine,
            items: items,
            itemKey: (id) => id,
            enter: _enter,
            exit: _exit,
            builder: (_, id, node) {
              onNode(id, node);
              return _Tile(id);
            },
          ),
        ],
      ),
    );

void main() {
  for (final (name, build) in <(String, _Build)>[
    ('GerakPresence', _column),
    ('SliverGerakPresence', _sliver),
  ]) {
    group('$name, an item that comes back while it leaves', () {
      late ManualClock clock;
      late Engine<Object?> engine;
      late Map<String, GerakNode> nodes;

      setUp(() {
        clock = ManualClock();
        engine = createEngine<Object?>(clock: clock, writer: WidgetWriter());
        nodes = {};
      });
      tearDown(() => engine.dispose());

      Future<void> show(WidgetTester tester, List<String> items) =>
          tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: Align(
                alignment: Alignment.topLeft,
                child: build(engine, items, (id, node) => nodes[id] = node),
              ),
            ),
          );

      Future<List<double>> go(
        WidgetTester tester,
        GerakNode node,
        int ms,
      ) async {
        final xs = <double>[];
        for (var t = 0; t < ms; t += 5) {
          clock.step(5);
          await tester.pump();
          xs.add(node.pose['x'] ?? 0);
        }
        return xs;
      }

      _TileState tile(WidgetTester tester, String id) => tester.state(
        find.byWidgetPredicate((widget) => widget is _Tile && widget.id == id),
      );

      testWidgets('keeps its widget and turns round without a jolt', (
        tester,
      ) async {
        await show(tester, ['a', 'b', 'c']);
        final node = nodes['b']!;
        tile(tester, 'b').count = 7;

        await show(tester, ['a', 'c']);
        final out = await go(tester, node, 100);
        expect(node.state, NodeState.leaving);
        await show(tester, ['a', 'b', 'c']);
        expect(node.state, NodeState.placed);
        final back = await go(tester, node, 800);

        expect(tester.takeException(), isNull);
        expect(nodes['b'], same(node));
        expect(tile(tester, 'b').count, 7);
        // It went at 1.5 px a step and goes on so at first: no stop and no step in its speed.
        final xs = [...out, ...back];
        expect(xs[20] - xs[19], greaterThan(0.5));
        for (var i = 2; i < xs.length; i += 1) {
          final change = (xs[i] - xs[i - 1]) - (xs[i - 1] - xs[i - 2]);
          expect(change.abs(), lessThan(1), reason: 'at ${i * 5} ms');
        }
        expect(node.pose['x'], closeTo(0, 0.1));
        expect(node.opacity, closeTo(1, 0.01));
      });

      testWidgets('can leave and come back again, and leave for good', (
        tester,
      ) async {
        await show(tester, ['a', 'b']);
        final node = nodes['b']!;
        for (var i = 0; i < 3; i += 1) {
          await show(tester, ['a']);
          await go(tester, node, 60);
          await show(tester, ['a', 'b']);
          await go(tester, node, 40);
        }
        expect(nodes['b'], same(node));

        await show(tester, ['a']);
        await go(tester, node, 400);
        expect(tester.takeException(), isNull);
        expect(find.byType(_Tile), findsOneWidget);
        expect(node.state, NodeState.removed);
      });
    });
  }

  testWidgets('SliverGerakPresence keeps the order of what leaves beside it', (
    tester,
  ) async {
    final clock = ManualClock();
    final engine = createEngine<Object?>(clock: clock, writer: WidgetWriter());
    addTearDown(engine.dispose);
    Future<void> show(List<String> items) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: _sliver(engine, items, (_, _) {}),
        ),
      ),
    );

    await show(['a', 'b', 'c']);
    await show(['a']);
    clock.step(50);
    await tester.pump();
    await show(['a', 'b']);
    await tester.pump();
    expect(
      [
        for (final tile in tester.widgetList<_Tile>(find.byType(_Tile)))
          tile.id,
      ],
      ['a', 'b', 'c'],
    );
  });
}
