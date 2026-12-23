import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

Widget host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(alignment: Alignment.topLeft, child: child),
);

/// A list of boxes, each in a [Moved], shown in [order].
class Boxes extends StatefulWidget {
  final Map<String, GerakNode> nodes;
  final List<String> order;
  final bool scrolling;
  const Boxes({
    super.key,
    required this.nodes,
    required this.order,
    this.scrolling = false,
  });

  @override
  State<Boxes> createState() => BoxesState();
}

class BoxesState extends State<Boxes> {
  late List<String> order = [...widget.order];

  void reorder(List<String> to) => setState(() => order = [...to]);

  Widget _box(String name) => Moved(
    key: ValueKey(name),
    node: widget.nodes[name]!,
    child: SizedBox(key: ValueKey('box $name'), width: 100, height: 40),
  );

  @override
  Widget build(BuildContext context) => widget.scrolling
      ? SizedBox(
          width: 100,
          height: 400,
          child: ListView(children: [for (final n in order) _box(n)]),
        )
      : Column(
          mainAxisSize: MainAxisSize.min,
          children: [for (final n in order) _box(n)],
        );
}

void main() {
  var elapsed = 0.0;
  late FrameClock clock;
  late Engine<GerakNode> engine;
  late Map<String, GerakNode> nodes;
  late Map<String, GerakElement<GerakNode>> elements;

  setUp(() {
    elapsed = 0;
    clock = FrameClock(now: () => elapsed);
    engine = createEngine(clock: clock, writer: WidgetWriter());
    nodes = {
      for (final n in ['a', 'b', 'c']) n: GerakNode(name: n),
    };
    elements = {
      for (final MapEntry(:key, :value) in nodes.entries)
        key: engine.element(value, const {'x': 0, 'y': 0}),
    };
  });

  tearDown(() {
    engine.dispose();
    clock.stop();
  });

  Future<void> frame(WidgetTester tester) async {
    elapsed += 16;
    await tester.pump(const Duration(milliseconds: 16));
  }

  Offset shown(WidgetTester tester, String name) =>
      tester.getCenter(find.byKey(ValueKey('box $name')));

  testWidgets('place is the layout centre, without the node\'s own pose', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(Boxes(nodes: nodes, order: const ['a', 'b', 'c'])),
    );
    elements['b']!.run(
      easeTo,
      const EaseToParams(to: {'x': 30, 'y': 7}, ms: 1),
    );
    await frame(tester);
    await frame(tester);
    expect(shown(tester, 'b'), const Offset(80, 67));
    expect(place(nodes['b']!), const Offset(50, 60));
    expect(place(nodes['c']!, origin: nodes['a']), const Offset(50, 100));
    expect(place(GerakNode()), isNull);
  });

  testWidgets('place with drawn counts the node\'s own pose and alignment', (
    tester,
  ) async {
    final left = GerakNode(name: 'left');
    final shrunk = engine.element(left, const {'scale': 1});
    await tester.pumpWidget(
      host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Boxes(nodes: nodes, order: const ['a', 'b', 'c']),
            Moved(
              node: left,
              alignment: Alignment.centerLeft,
              child: const SizedBox(width: 100, height: 40),
            ),
          ],
        ),
      ),
    );
    elements['b']!.run(
      easeTo,
      const EaseToParams(to: {'x': 30, 'y': 7}, ms: 1),
    );
    shrunk.run(easeTo, const EaseToParams(to: {'scale': 0.5}, ms: 1));
    await frame(tester);
    await frame(tester);
    expect(place(nodes['b']!, drawn: true), const Offset(80, 67));
    expect(place(left), const Offset(50, 140));
    // Scaled by half about its left edge: its centre is a quarter of the way along.
    expect(place(left, drawn: true), const Offset(25, 140));
    expect(place(nodes['a']!, drawn: true), place(nodes['a']!));
  });

  for (final scrolling in [false, true]) {
    testWidgets('a reorder keeps each box where it was drawn, then glides it '
        '${scrolling ? '(in a ListView)' : '(in a Column)'}', (tester) async {
      final key = GlobalKey<BoxesState>();
      await tester.pumpWidget(
        host(
          Boxes(
            key: key,
            nodes: nodes,
            order: const ['a', 'b', 'c'],
            scrolling: scrolling,
          ),
        ),
      );
      await frame(tester);
      final before = {for (final n in nodes.keys) n: shown(tester, n)};
      relayout(
        elements.values,
        () => key.currentState!.reorder(const ['c', 'a', 'b']),
      );
      await frame(tester);
      for (final n in nodes.keys) {
        expect(
          (shown(tester, n) - before[n]!).distance,
          lessThan(0.5),
          reason: '$n in the change frame',
        );
      }
      final last = {for (final n in nodes.keys) n: shown(tester, n)};
      for (var i = 0; i < 90; i++) {
        await frame(tester);
        for (final n in nodes.keys) {
          final now = shown(tester, n);
          expect(
            (now - last[n]!).distance,
            lessThan(12),
            reason: '$n jumped at frame $i',
          );
          last[n] = now;
        }
      }
      expect(shown(tester, 'c'), before['a']);
      expect(shown(tester, 'a'), before['b']);
      expect(shown(tester, 'b'), before['c']);
      expect(shown(tester, 'c'), place(nodes['c']!));
    });
  }

  testWidgets('a second relayout mid-glide adds to what is left', (
    tester,
  ) async {
    final key = GlobalKey<BoxesState>();
    await tester.pumpWidget(
      host(Boxes(key: key, nodes: nodes, order: const ['a', 'b', 'c'])),
    );
    await frame(tester);
    relayout(
      elements.values,
      () => key.currentState!.reorder(const ['c', 'b', 'a']),
    );
    for (var i = 0; i < 8; i++) {
      await frame(tester);
    }
    final early = shown(tester, 'a');
    await frame(tester);
    final previous = shown(tester, 'a');
    final speed = previous - early;
    relayout(
      elements.values,
      () => key.currentState!.reorder(const ['a', 'b', 'c']),
    );
    await frame(tester);
    final next = shown(tester, 'a');
    // Drawn where the glide had it, give or take one frame's travel.
    expect((next - previous).distance, lessThan(speed.distance + 1));
    for (var i = 0; i < 120; i++) {
      await frame(tester);
    }
    expect(shown(tester, 'a'), place(nodes['a']!));
    expect(shown(tester, 'a'), const Offset(50, 20));
  });

  testWidgets('a listed child of a moved listed parent shifts only within it', (
    tester,
  ) async {
    final parent = GerakNode(name: 'parent');
    final child = GerakNode(name: 'child');
    final parentEl = engine.element(parent, const {'x': 0});
    final childEl = engine.element(child, const {'x': 0});
    var top = 0.0;
    late StateSetter set;
    await tester.pumpWidget(
      host(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return Padding(
              padding: EdgeInsets.only(top: top),
              child: Moved(
                node: parent,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Moved(
                    node: child,
                    child: const SizedBox(
                      key: ValueKey('child'),
                      width: 20,
                      height: 20,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    await frame(tester);
    final before = tester.getCenter(find.byKey(const ValueKey('child')));
    relayout([childEl, parentEl], () => set(() => top = 50));
    await frame(tester);
    expect(tester.getCenter(find.byKey(const ValueKey('child'))), before);
    expect(parentEl.runs().where((r) => r.lane == relayoutLane), hasLength(1));
    expect(childEl.runs().where((r) => r.lane == relayoutLane), isEmpty);
    for (var i = 0; i < 120; i++) {
      await frame(tester);
    }
  });

  testWidgets('a node taken out by the change, or never laid out, is skipped', (
    tester,
  ) async {
    final key = GlobalKey<BoxesState>();
    await tester.pumpWidget(
      host(Boxes(key: key, nodes: nodes, order: const ['a', 'b', 'c'])),
    );
    await frame(tester);
    final loose = GerakNode();
    final looseEl = engine.element(loose, const {'x': 0});
    relayout([
      ...elements.values,
      looseEl,
    ], () => key.currentState!.reorder(const ['c', 'b']));
    await frame(tester);
    await frame(tester);
    expect(elements['a']!.runs().where((r) => r.lane == relayoutLane), isEmpty);
    expect(looseEl.runs(), isEmpty);
    expect(
      elements['c']!.runs().where((r) => r.lane == relayoutLane),
      hasLength(1),
    );
    for (var i = 0; i < 120; i++) {
      await frame(tester);
    }
  });

  testWidgets(
    'relayout accepts a spring token and lets explicit stiffness or damping override it',
    (tester) async {
      final key = GlobalKey<BoxesState>();
      await tester.pumpWidget(
        host(Boxes(key: key, nodes: nodes, order: const ['a', 'b', 'c'])),
      );
      await frame(tester);

      final recorded = <ShiftParams>[];
      final stop = engine.onCall((call) {
        if (call is RunCall<GerakNode>) {
          call.bound(<P>(move, params) {
            if (params is ShiftParams) recorded.add(params);
          });
        }
      });
      addTearDown(stop);

      final fast = GerakMotion.standardDefaults.spatial.fast;
      relayout(
        elements.values,
        () => key.currentState!.reorder(const ['c', 'a', 'b']),
        spring: fast,
      );
      await frame(tester);
      expect(recorded, isNotEmpty);
      for (final params in recorded) {
        expect(params.spring, equals(fast));
        expect(params.stiffness, isNull);
        expect(params.damping, isNull);
      }

      // Fast spatial spring (stiffness 1400) settles within ~15 frames (240 ms).
      for (var i = 0; i < 20; i++) {
        await frame(tester);
      }
      expect(
        (shown(tester, 'c') - place(nodes['c']!)!).distance,
        lessThan(0.5),
      );

      recorded.clear();
      relayout(
        elements.values,
        () => key.currentState!.reorder(const ['a', 'b', 'c']),
        spring: fast,
        stiffness: 170,
        damping: 26,
      );
      await frame(tester);
      expect(recorded, isNotEmpty);
      for (final params in recorded) {
        expect(params.spring, equals(fast));
        expect(params.stiffness, equals(170));
        expect(params.damping, equals(26));
      }

      // With explicit softer stiffness/damping overriding fast, still mid-glide after 6 frames.
      for (var i = 0; i < 6; i++) {
        await frame(tester);
      }
      expect(
        (shown(tester, 'c') - place(nodes['c']!)!).distance,
        greaterThan(10),
      );

      for (var i = 0; i < 120; i++) {
        await frame(tester);
      }
      expect(
        (shown(tester, 'c') - place(nodes['c']!)!).distance,
        lessThan(0.5),
      );
    },
  );

  testWidgets('relayout under reduced motion draws each at its new place', (
    tester,
  ) async {
    engine.policy = MotionPolicy.reduced;
    final key = GlobalKey<BoxesState>();
    await tester.pumpWidget(
      host(Boxes(key: key, nodes: nodes, order: const ['a', 'b', 'c'])),
    );
    await frame(tester);
    relayout(elements.values, () => key.currentState!.reorder(['c', 'a', 'b']));
    for (var i = 0; i < 4; i++) {
      await frame(tester);
      double top(String name) =>
          tester.getTopLeft(find.byKey(ValueKey('box $name'))).dy;
      expect([top('c'), top('a'), top('b')], [0, 40, 80], reason: 'frame $i');
    }
  });
}
