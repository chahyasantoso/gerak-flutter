// Tests for GerakTheater and Prop: states, presence, depth order, effects, nodeOf, repaints,
// reduced motion, engine changes, and disposal.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:gerak_flutter/theater.dart';

sealed class _Order {
  const _Order();
}

final class _Packed extends _Order {
  final int items;
  const _Packed(this.items);
}

final class _Driven extends _Order {
  final double km;
  const _Driven(this.km);
}

final class _Delivered extends _Order {
  const _Delivered();
}

sealed class _Effect {
  const _Effect();
}

final class _Bump extends _Effect {
  const _Bump();
}

class _CounterBox extends StatefulWidget {
  final String label;
  const _CounterBox({required this.label});

  @override
  State<_CounterBox> createState() => _CounterBoxState();
}

class _CounterBoxState extends State<_CounterBox> {
  int count = 0;

  void increment() => setState(() => count += 1);

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 40, height: 40, child: Text('${widget.label}:$count'));
}

void main() {
  Widget wrap(Widget child) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: child),
  );

  GerakStage makeStage({MotionPolicy policy = MotionPolicy.full}) =>
      GerakStage(policy: policy);

  testWidgets('tells a frame log each change of state, without its data', (
    tester,
  ) async {
    final stage = makeStage();
    addTearDown(stage.dispose);
    final told = <String>[];
    final frames = FrameLog(onReport: (report) => told.add(report.what))
      ..start();
    addTearDown(frames.stop);
    Widget page(_Order order) => wrap(
      GerakTheater<_Order, Never>(
        engine: stage.engine,
        state: order,
        frames: frames,
        props: const [],
      ),
    );
    await tester.pumpWidget(page(const _Packed(1)));
    await tester.pumpWidget(page(const _Packed(2)));
    await tester.pumpWidget(page(const _Driven(1)));
    await tester.pump(const Duration(seconds: 6));
    expect(told, ['_Packed > _Driven', '_Packed > _Driven, after']);
  });

  testWidgets('Prop.of shows a role that has no widget', (tester) async {
    final stage = makeStage();
    addTearDown(stage.dispose);
    final role = Role<_Order, _Effect>(
      'box',
      at: (order) => order is _Packed ? const {'x': 10} : null,
      go: (_, _) => Go.jump,
      leaves: (_, _) => const Off({}, Jump()),
      away: const {'y': 5},
      timed: (_, _) => null,
      feels: (_) => null,
    );
    final prop = Prop.of(role, child: const SizedBox());
    expect(prop.name, 'box');
    expect(prop.at, same(role.at));
    expect(prop.go, same(role.go));
    expect(prop.leaves, same(role.leaves));
    expect(prop.away, same(role.away));
    expect(prop.timed, same(role.timed));
    expect(prop.feels, same(role.feels));
  });

  testWidgets('places props from the first frame and moves on state change', (
    tester,
  ) async {
    final stage = makeStage();
    addTearDown(stage.dispose);

    GerakNode? parcelNode;
    Widget build(_Order order) => wrap(
      GerakTheater<_Order, Never>(
        engine: stage.engine,
        state: order,
        props: [
          Prop<_Order, Never>(
            'parcel',
            at: (s) => switch (s) {
              _Packed() => const {'x': -40},
              _Driven() => const {'x': 0},
              _Delivered() => const {'x': 60},
            },
            go: (_, _) => const Glide(160),
            child: Builder(
              builder: (context) {
                parcelNode = GerakTheater.nodeOf(context);
                return const SizedBox(width: 30, height: 30);
              },
            ),
          ),
        ],
      ),
    );

    await tester.pumpWidget(build(const _Packed(2)));
    expect(parcelNode, isNotNull);
    expect(parcelNode!.read('x'), -40);

    await tester.pumpWidget(build(const _Delivered()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(parcelNode!.read('x'), closeTo(60, 0.5));
  });

  testWidgets(
    'same state with new data moves nothing when place is unchanged',
    (tester) async {
      final stage = makeStage();
      addTearDown(stage.dispose);

      GerakNode? parcelNode;
      Widget build(_Order order) => wrap(
        GerakTheater<_Order, Never>(
          engine: stage.engine,
          state: order,
          props: [
            Prop<_Order, Never>(
              'parcel',
              at: (s) => switch (s) {
                _Packed() => const {'x': 10},
                _Driven() => const {'x': 50},
                _Delivered() => const {'x': 90},
              },
              child: Builder(
                builder: (context) {
                  parcelNode = GerakTheater.nodeOf(context);
                  return const SizedBox(width: 20, height: 20);
                },
              ),
            ),
          ],
        ),
      );

      await tester.pumpWidget(build(const _Packed(1)));
      final writesBefore = parcelNode!.writes;
      await tester.pumpWidget(build(const _Packed(5)));
      await tester.pump(const Duration(milliseconds: 32));
      expect(parcelNode!.writes, writesBefore);
      expect(parcelNode!.read('x'), 10);
    },
  );

  testWidgets(
    'coming, leaving, and called back keeps State object and blocks taps while leaving',
    (tester) async {
      final stage = makeStage();
      addTearDown(stage.dispose);

      var taps = 0;
      Widget build(_Order order) => wrap(
        GerakTheater<_Order, Never>(
          engine: stage.engine,
          state: order,
          props: [
            Prop<_Order, Never>.during(
              'tag',
              on: (s) => s is _Packed,
              here: const {'x': 0, 'opacity': 1},
              away: const {'x': 0, 'opacity': 0},
              leaves: (_, _) => const Back(Glide(300)),
              go: (_, _) => const Glide(200),
              child: GestureDetector(
                onTap: () => taps += 1,
                child: const _CounterBox(label: 'tag'),
              ),
            ),
          ],
        ),
      );

      await tester.pumpWidget(build(const _Packed(1)));
      final state1 = tester.state<_CounterBoxState>(find.byType(_CounterBox));
      state1.increment();
      await tester.pump();
      expect(find.text('tag:1'), findsOneWidget);

      await tester.tap(find.byType(_CounterBox));
      expect(taps, 1);

      // Start leaving.
      await tester.pumpWidget(build(const _Driven(2)));
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('tag:1'), findsOneWidget);

      // Taps are blocked while leaving.
      await tester.tap(find.byType(_CounterBox), warnIfMissed: false);
      expect(taps, 1);

      // Call it back before exit completes: same State object lives on.
      await tester.pumpWidget(build(const _Packed(2)));
      await tester.pump(const Duration(milliseconds: 250));
      final state2 = tester.state<_CounterBoxState>(find.byType(_CounterBox));
      expect(identical(state1, state2), isTrue);
      expect(find.text('tag:1'), findsOneWidget);

      // Now let it leave all the way.
      await tester.pumpWidget(build(const _Delivered()));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 32));
      expect(find.byType(_CounterBox), findsNothing);
    },
  );

  testWidgets('leaving prop is excluded from semantics', (tester) async {
    final stage = makeStage();
    addTearDown(stage.dispose);
    final semantics = tester.ensureSemantics();

    Widget build(_Order order) => wrap(
      GerakTheater<_Order, Never>(
        engine: stage.engine,
        state: order,
        props: [
          Prop<_Order, Never>.during(
            'badge',
            on: (s) => s is _Packed,
            here: const {'opacity': 1},
            away: const {'opacity': 0},
            leaves: (_, _) => const Back(Glide(300)),
            child: Semantics(
              label: 'packing badge',
              child: const SizedBox(width: 40, height: 40),
            ),
          ),
        ],
      ),
    );

    await tester.pumpWidget(build(const _Packed(1)));
    expect(find.semantics.byLabel('packing badge'), findsOne);

    await tester.pumpWidget(build(const _Driven(1)));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.semantics.byLabel('packing badge'), findsNothing);
    semantics.dispose();
  });

  testWidgets('Off exit and its successor can both be shown at once', (
    tester,
  ) async {
    final stage = makeStage();
    addTearDown(stage.dispose);

    Widget build(_Order order) => wrap(
      GerakTheater<_Order, Never>(
        engine: stage.engine,
        state: order,
        props: [
          Prop<_Order, Never>.during(
            'slip',
            on: (s) => s is _Packed,
            here: const {'y': 0},
            leaves: (_, _) => const Off({'y': 100, 'opacity': 0}, Glide(300)),
            child: const _CounterBox(label: 'slip'),
          ),
        ],
      ),
    );

    await tester.pumpWidget(build(const _Packed(1)));
    expect(find.byType(_CounterBox), findsOneWidget);

    // Tear off.
    await tester.pumpWidget(build(const _Driven(1)));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byType(_CounterBox), findsOneWidget);

    // Bring back while old one is still leaving: both are in the tree.
    await tester.pumpWidget(build(const _Packed(2)));
    await tester.pump(const Duration(milliseconds: 32));
    expect(find.byType(_CounterBox), findsNWidgets(2));

    // After old one finishes leaving, only the successor remains.
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 32));
    expect(find.byType(_CounterBox), findsOneWidget);
  });

  testWidgets('depth order is preserved, including for leaving props', (
    tester,
  ) async {
    final stage = makeStage();
    addTearDown(stage.dispose);

    Widget build(_Order order) => wrap(
      GerakTheater<_Order, Never>(
        engine: stage.engine,
        state: order,
        props: [
          Prop<_Order, Never>.always(
            'back',
            child: const SizedBox(key: ValueKey('back'), width: 20, height: 20),
          ),
          Prop<_Order, Never>.during(
            'mid',
            on: (s) => s is _Packed,
            leaves: (_, _) => const Back(Glide(300)),
            child: const SizedBox(key: ValueKey('mid'), width: 20, height: 20),
          ),
          Prop<_Order, Never>.always(
            'front',
            child: const SizedBox(
              key: ValueKey('front'),
              width: 20,
              height: 20,
            ),
          ),
        ],
      ),
    );

    List<String> orderInStack() {
      final stack = tester.widget<Stack>(find.byType(Stack));
      return [
        for (final child in stack.children)
          if (child is Moved) child.node.name,
      ];
    }

    await tester.pumpWidget(build(const _Packed(1)));
    expect(orderInStack(), ['back', 'mid', 'front']);

    // mid leaves: stays in front of back and behind front.
    await tester.pumpWidget(build(const _Driven(1)));
    await tester.pump(const Duration(milliseconds: 60));
    expect(orderInStack(), ['back', 'mid', 'front']);

    // After exit completes, mid is gone.
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 32));
    expect(orderInStack(), ['back', 'front']);
  });

  testWidgets('effects stream knocks props that feel it', (tester) async {
    final stage = makeStage();
    addTearDown(stage.dispose);
    final effects = StreamController<_Effect>.broadcast();
    addTearDown(effects.close);

    GerakNode? parcelNode;
    await tester.pumpWidget(
      wrap(
        GerakTheater<_Order, _Effect>(
          engine: stage.engine,
          state: const _Packed(1),
          effects: effects.stream,
          props: [
            Prop<_Order, _Effect>.always(
              'parcel',
              feels: (e) => switch (e) {
                _Bump() => const Knock({'x': 400}, ms: 200),
              },
              child: Builder(
                builder: (context) {
                  parcelNode = GerakTheater.nodeOf(context);
                  return const SizedBox(width: 20, height: 20);
                },
              ),
            ),
          ],
        ),
      ),
    );

    effects.add(const _Bump());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(parcelNode!.read('x'), greaterThan(1));

    await tester.pump(const Duration(milliseconds: 500));
    expect(parcelNode!.read('x'), closeTo(0, 0.5));
  });

  testWidgets('props added to and taken off the list enter and leave', (
    tester,
  ) async {
    final stage = makeStage();
    addTearDown(stage.dispose);

    Widget build(bool showExtra) => wrap(
      GerakTheater<_Order, Never>(
        engine: stage.engine,
        state: const _Packed(1),
        props: [
          Prop<_Order, Never>.always(
            'base',
            child: const SizedBox(width: 20, height: 20),
          ),
          if (showExtra)
            Prop<_Order, Never>.always(
              'extra',
              leaves: (_, _) => const Back(Glide(120)),
              child: const Text('extra'),
            ),
        ],
      ),
    );

    await tester.pumpWidget(build(false));
    expect(find.text('extra'), findsNothing);

    await tester.pumpWidget(build(true));
    await tester.pump(const Duration(milliseconds: 32));
    expect(find.text('extra'), findsOneWidget);

    await tester.pumpWidget(build(false));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 32));
    expect(find.text('extra'), findsNothing);
  });

  testWidgets('GerakTheater.nodeOf works with Painted and Posed', (
    tester,
  ) async {
    final stage = makeStage();
    addTearDown(stage.dispose);

    final paintedValues = <double>[];
    final builtValues = <double>[];

    Widget build(_Order order) => wrap(
      GerakTheater<_Order, Never>(
        engine: stage.engine,
        state: order,
        props: [
          Prop<_Order, Never>(
            'meter',
            at: (s) => switch (s) {
              _Packed() => const {'fill': 0.2},
              _Driven() => const {'fill': 0.8},
              _Delivered() => const {'fill': 1.0},
            },
            go: (_, _) => Go.jump,
            child: Builder(
              builder: (context) {
                final node = GerakTheater.nodeOf(context);
                return Painted(
                  node: node,
                  size: const Size(30, 30),
                  paint: (_, _, numbers) =>
                      paintedValues.add(numbers['fill'] ?? 0),
                  child: Posed<double>(
                    node: node,
                    pick: (pose) => pose['fill'] ?? 0,
                    builder: (_, fill, _) {
                      builtValues.add(fill);
                      return const SizedBox(width: 30, height: 30);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );

    await tester.pumpWidget(build(const _Packed(1)));
    await tester.pumpWidget(build(const _Driven(3)));
    await tester.pump(const Duration(milliseconds: 32));
    expect(paintedValues.last, closeTo(0.8, 0.01));
    expect(builtValues.last, closeTo(0.8, 0.01));
  });

  testWidgets(
    'a prop that only moves paints and builds nothing, nor does the page',
    (tester) async {
      final stage = makeStage();
      addTearDown(stage.dispose);

      var painted = 0;
      var built = 0;

      Widget build(_Order order) => Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: const ValueKey('page'),
          child: Center(
            child: GerakTheater<_Order, Never>(
              engine: stage.engine,
              state: order,
              props: [
                Prop<_Order, Never>(
                  'parcel',
                  at: (s) => switch (s) {
                    _Packed() => const {'x': 0},
                    _Driven() => const {'x': 120},
                    _Delivered() => const {'x': 200},
                  },
                  go: (_, _) => const Glide(240),
                  child: Builder(
                    builder: (context) {
                      final node = GerakTheater.nodeOf(context);
                      return Painted(
                        node: node,
                        size: const Size(40, 40),
                        paint: (_, _, _) => painted += 1,
                        child: Posed<double>(
                          node: node,
                          pick: (pose) => pose['fill'] ?? 0,
                          builder: (_, _, _) {
                            built += 1;
                            return const SizedBox(width: 40, height: 40);
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.pumpWidget(build(const _Packed(1)));
      final around = RepaintTracker.of(
        tester.renderObject(find.byKey(const ValueKey('page'))),
      );
      await tester.pumpWidget(build(const _Driven(5)));
      // Reset after the state-change build itself.
      painted = 0;
      built = 0;
      around.sample();
      final repaintsStart = around.repaints;

      for (var i = 0; i < 12; i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
        around.sample();
      }

      expect(around.repaints - repaintsStart, 0, reason: 'the page round it');
      expect(painted, 0, reason: 'the moving prop');
      expect(built, 0, reason: 'Posed inside the moving prop');
    },
  );

  testWidgets('reduced motion from start and switched on halfway', (
    tester,
  ) async {
    final stage = makeStage(policy: MotionPolicy.reduced);
    addTearDown(stage.dispose);

    GerakNode? parcelNode;
    Widget build(_Order order) => wrap(
      GerakTheater<_Order, Never>(
        engine: stage.engine,
        state: order,
        props: [
          Prop<_Order, Never>(
            'parcel',
            at: (s) => switch (s) {
              _Packed() => const {'x': 0},
              _Driven() => const {'x': 100},
              _Delivered() => const {'x': 200},
            },
            go: (_, _) => const Glide(400),
            child: Builder(
              builder: (context) {
                parcelNode = GerakTheater.nodeOf(context);
                return const SizedBox(width: 20, height: 20);
              },
            ),
          ),
        ],
      ),
    );

    await tester.pumpWidget(build(const _Packed(1)));
    await tester.pumpWidget(build(const _Driven(1)));
    await tester.pump(const Duration(milliseconds: 16));
    expect(parcelNode!.read('x'), closeTo(100, 0.5));

    // Switch to full motion, start a move, then switch reduced on halfway.
    stage.policy = MotionPolicy.full;
    await tester.pumpWidget(build(const _Delivered()));
    await tester.pump(const Duration(milliseconds: 64));
    expect(parcelNode!.read('x'), lessThan(190));

    stage.policy = MotionPolicy.reduced;
    await tester.pump(const Duration(milliseconds: 16));
    expect(parcelNode!.read('x'), closeTo(200, 0.5));
  });

  testWidgets('uses GerakStageScope and restarts on a new engine', (
    tester,
  ) async {
    final stageA = makeStage();
    final stageB = makeStage();
    addTearDown(stageA.dispose);
    addTearDown(stageB.dispose);

    GerakNode? parcelNode;
    Widget build(GerakStage stage, _Order order) => wrap(
      GerakStageScope(
        stage: stage,
        child: GerakTheater<_Order, Never>(
          state: order,
          props: [
            Prop<_Order, Never>(
              'parcel',
              at: (s) => switch (s) {
                _Packed() => const {'x': 12},
                _Driven() => const {'x': 44},
                _Delivered() => const {'x': 88},
              },
              child: Builder(
                builder: (context) {
                  parcelNode = GerakTheater.nodeOf(context);
                  return const SizedBox(width: 20, height: 20);
                },
              ),
            ),
          ],
        ),
      ),
    );

    await tester.pumpWidget(build(stageA, const _Packed(1)));
    final nodeA = parcelNode!;
    expect(nodeA.read('x'), 12);

    await tester.pumpWidget(build(stageB, const _Driven(2)));
    final nodeB = parcelNode!;
    expect(identical(nodeA, nodeB), isFalse);
    expect(nodeB.read('x'), 44);
  });

  testWidgets('a prop swapped for another has both in its place for a while', (
    tester,
  ) async {
    final stage = makeStage();
    addTearDown(stage.dispose);

    Widget build(List<String> names) => wrap(
      GerakTheater<_Order, Never>(
        engine: stage.engine,
        state: const _Delivered(),
        props: [
          for (final name in names)
            Prop.always(
              name,
              leaves: (_, _) => const Back(Glide(300)),
              child: const SizedBox.square(dimension: 20),
            ),
        ],
      ),
    );
    List<String> shown() => [
      for (final moved in tester.widgetList<Moved>(find.byType(Moved)))
        moved.node.name,
    ];

    await tester.pumpWidget(build(['floor', 'red', 'lamp']));
    await tester.pumpWidget(build(['floor', 'blue', 'lamp']));
    await tester.pump(const Duration(milliseconds: 60));
    expect(shown().first, 'floor');
    expect(shown().last, 'lamp');
    expect(shown(), unorderedEquals(['floor', 'red', 'blue', 'lamp']));

    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 16));
    expect(shown(), ['floor', 'blue', 'lamp']);
  });

  testWidgets('a theater may be empty, and be filled and emptied', (
    tester,
  ) async {
    final stage = makeStage();
    addTearDown(stage.dispose);

    Widget build(List<Prop<_Order, Never>> props) => wrap(
      GerakTheater<_Order, Never>(
        engine: stage.engine,
        state: const _Delivered(),
        props: props,
      ),
    );
    await tester.pumpWidget(build(const []));
    expect(find.byType(Moved), findsNothing);
    await tester.pumpWidget(
      build([Prop.always('box', child: const SizedBox.square(dimension: 20))]),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Moved), findsOneWidget);
    await tester.pumpWidget(build(const []));
    await tester.pumpAndSettle();
    expect(find.byType(Moved), findsNothing);
    expect(stage.engine.inspectAll(), isEmpty);
  });

  testWidgets('disposal while a prop is leaving leaves no errors or timers', (
    tester,
  ) async {
    final stage = makeStage();
    addTearDown(stage.dispose);

    Widget build(bool mounted, _Order order) => wrap(
      mounted
          ? GerakTheater<_Order, Never>(
              engine: stage.engine,
              state: order,
              props: [
                Prop<_Order, Never>.during(
                  'tag',
                  on: (s) => s is _Packed,
                  leaves: (_, _) => const Back(Glide(300)),
                  child: const SizedBox(width: 20, height: 20),
                ),
              ],
            )
          : const SizedBox.shrink(),
    );

    await tester.pumpWidget(build(true, const _Packed(1)));
    await tester.pumpWidget(build(true, const _Driven(1)));
    await tester.pump(const Duration(milliseconds: 50));

    // Unmount while tag is leaving.
    await tester.pumpWidget(build(false, const _Driven(1)));
    await tester.pump(const Duration(milliseconds: 400));
    expect(stage.engine.inspectAll(), isEmpty);
  });
}
