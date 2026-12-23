import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(alignment: Alignment.topLeft, child: child),
);

Widget _tile({
  required String id,
  double width = 120,
  double height = 40,
  String? text,
}) => SizedBox(
  key: ValueKey<String>('tile-$id'),
  width: width,
  height: height,
  child: ColoredBox(
    color: const Color(0xFF2B5B84),
    child: Align(alignment: Alignment.centerLeft, child: Text(text ?? id)),
  ),
);

class _ReorderHarness extends StatefulWidget {
  final Engine<Object?>? engine;
  final List<String> initialItems;
  final Axis scrollDirection;
  final ScrollController? scrollController;
  final Duration longPressDelay;
  final double autoScrollEdgeExtent;
  final double autoScrollSpeed;
  final bool? reduced;
  final ReorderItemLabel<String>? itemLabel;
  final double itemWidth;
  final double itemHeight;
  final void Function(int oldIndex, int newIndex)? onReorderObserved;
  final void Function(String id, GerakNode node, ReorderItemContext reorder)?
  onBuildItem;

  const _ReorderHarness({
    super.key,
    this.engine,
    required this.initialItems,
    this.scrollDirection = Axis.vertical,
    this.scrollController,
    this.longPressDelay = const Duration(milliseconds: 500),
    this.autoScrollEdgeExtent = 56,
    this.autoScrollSpeed = 360,
    this.reduced,
    this.itemLabel,
    this.itemWidth = 120,
    this.itemHeight = 40,
    this.onReorderObserved,
    this.onBuildItem,
  });

  @override
  State<_ReorderHarness> createState() => _ReorderHarnessState();
}

class _ReorderHarnessState extends State<_ReorderHarness> {
  late List<String> items = [...widget.initialItems];

  void _handleReorder(int oldIndex, int newIndex) {
    widget.onReorderObserved?.call(oldIndex, newIndex);
    setState(() {
      final moved = items.removeAt(oldIndex);
      items.insert(newIndex, moved);
    });
  }

  @override
  Widget build(BuildContext context) => GerakReorder<String>(
    engine: widget.engine,
    items: items,
    itemKey: (id) => id,
    scrollDirection: widget.scrollDirection,
    scrollController: widget.scrollController,
    longPressDelay: widget.longPressDelay,
    autoScrollEdgeExtent: widget.autoScrollEdgeExtent,
    autoScrollSpeed: widget.autoScrollSpeed,
    reduced: widget.reduced,
    itemLabel: widget.itemLabel,
    onReorder: _handleReorder,
    builder: (_, id, node, reorder) {
      widget.onBuildItem?.call(id, node, reorder);
      return _tile(id: id, width: widget.itemWidth, height: widget.itemHeight);
    },
  );
}

class _ReorderScene extends StatefulWidget {
  const _ReorderScene();

  @override
  State<_ReorderScene> createState() => _ReorderSceneState();
}

class _ReorderSceneState extends State<_ReorderScene> {
  final GerakStage _stage = GerakStage();
  final List<String> _items = ['a', 'b', 'c'];

  @override
  void dispose() {
    _stage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: GerakStageScope(
      stage: _stage,
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GerakReorder<String>(
            items: _items,
            itemKey: (id) => id,
            longPressDelay: const Duration(milliseconds: 200),
            onReorder: (oldIndex, newIndex) {
              setState(() {
                final moved = _items.removeAt(oldIndex);
                _items.insert(newIndex, moved);
              });
            },
            builder: (_, id, _, _) => _tile(id: id, width: 160, height: 48),
          ),
        ),
      ),
    ),
  );
}

List<(int id, String label)> _customActionsOf(SemanticsNode node) {
  final ids = node.getSemanticsData().customSemanticsActionIds;
  if (ids == null) return const [];
  return [
    for (final id in ids)
      (id, CustomSemanticsAction.getAction(id)?.label ?? ''),
  ];
}

SemanticsNode _itemSemanticsNode(WidgetTester tester, String id) {
  final semanticsFinder = find.ancestor(
    of: find.byKey(ValueKey<String>('tile-$id')),
    matching: find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.container,
    ),
  );
  return tester.getSemantics(semanticsFinder.first);
}

void main() {
  group(ReorderState, () {
    test('supports exhaustive switch, getters, equality, and toString', () {
      const states = <ReorderState>[
        IdleReorder(),
        LiftedReorder(key: 'a', index: 0),
        DraggingReorder(key: 'b', fromIndex: 1, targetIndex: 2, offset: 48),
        DroppingReorder(key: 'c', fromIndex: 2, toIndex: 0),
      ];

      final labels = <String>[
        for (final state in states)
          switch (state) {
            IdleReorder() => 'idle',
            LiftedReorder(:final key, :final index) => 'lifted:$key:$index',
            DraggingReorder(
              :final key,
              :final fromIndex,
              :final targetIndex,
              :final offset,
            ) =>
              'dragging:$key:$fromIndex->$targetIndex@$offset',
            DroppingReorder(:final key, :final fromIndex, :final toIndex) =>
              'dropping:$key:$fromIndex->$toIndex',
          },
      ];

      expect(
        labels,
        equals([
          'idle',
          'lifted:a:0',
          'dragging:b:1->2@48.0',
          'dropping:c:2->0',
        ]),
      );

      const idle = IdleReorder();
      expect(idle.isDragging, isFalse);
      expect(idle.isActive, isFalse);
      expect(idle.activeKey, isNull);
      expect(idle.isActiveKey('a'), isFalse);
      expect(IdleReorder(), equals(idle));
      expect(IdleReorder().hashCode, equals(idle.hashCode));
      expect(idle.toString(), equals('IdleReorder()'));

      const lifted = LiftedReorder(key: 'a', index: 0);
      expect(lifted.isDragging, isFalse);
      expect(lifted.isActive, isTrue);
      expect(lifted.activeKey, equals('a'));
      expect(lifted.isActiveKey('a'), isTrue);
      expect(lifted.isActiveKey('b'), isFalse);
      expect(const LiftedReorder(key: 'a', index: 0), equals(lifted));
      expect(
        const LiftedReorder(key: 'a', index: 0).hashCode,
        equals(lifted.hashCode),
      );
      expect(const LiftedReorder(key: 'a', index: 1), isNot(equals(lifted)));
      expect(lifted.toString(), contains('LiftedReorder'));

      const dragging = DraggingReorder(
        key: 'b',
        fromIndex: 1,
        targetIndex: 2,
        offset: 48,
      );
      expect(dragging.isDragging, isTrue);
      expect(dragging.isActive, isTrue);
      expect(dragging.activeKey, equals('b'));
      expect(dragging.isActiveKey('b'), isTrue);
      expect(dragging.isActiveKey('a'), isFalse);
      expect(
        const DraggingReorder(
          key: 'b',
          fromIndex: 1,
          targetIndex: 2,
          offset: 48,
        ),
        equals(dragging),
      );
      expect(
        const DraggingReorder(
          key: 'b',
          fromIndex: 1,
          targetIndex: 2,
          offset: 48,
        ).hashCode,
        equals(dragging.hashCode),
      );
      expect(
        const DraggingReorder(
          key: 'b',
          fromIndex: 1,
          targetIndex: 0,
          offset: 48,
        ),
        isNot(equals(dragging)),
      );
      expect(dragging.toString(), contains('DraggingReorder'));

      const dropping = DroppingReorder(key: 'c', fromIndex: 2, toIndex: 0);
      expect(dropping.isDragging, isFalse);
      expect(dropping.isActive, isTrue);
      expect(dropping.activeKey, equals('c'));
      expect(dropping.isActiveKey('c'), isTrue);
      expect(dropping.isActiveKey('b'), isFalse);
      expect(
        const DroppingReorder(key: 'c', fromIndex: 2, toIndex: 0),
        equals(dropping),
      );
      expect(
        const DroppingReorder(key: 'c', fromIndex: 2, toIndex: 0).hashCode,
        equals(dropping.hashCode),
      );
      expect(
        const DroppingReorder(key: 'c', fromIndex: 2, toIndex: 1),
        isNot(equals(dropping)),
      );
      expect(dropping.toString(), contains('DroppingReorder'));
    });
  });

  group(GerakReorder, () {
    testWidgets(
      'long-press lifts item to LiftedReorder, scales toward 1.04, renders liftShadows, and keeps scale 1.0 under reduced motion',
      (tester) async {
        var elapsed = 0.0;
        final clock = FrameClock(now: () => elapsed);
        final engine = createEngine<Object?>(
          clock: clock,
          writer: WidgetWriter(),
        );
        addTearDown(() {
          engine.dispose();
          clock.stop();
        });

        Future<void> advanceMs(int ms) async {
          const step = 16;
          var remaining = ms;
          while (remaining > 0) {
            final chunk = remaining < step ? remaining : step;
            elapsed += chunk;
            await tester.pump(Duration(milliseconds: chunk));
            remaining -= chunk;
          }
        }

        final nodes = <String, GerakNode>{};
        final contexts = <String, ReorderItemContext>{};
        final reorders = <(int, int)>[];

        await tester.pumpWidget(
          _host(
            _ReorderHarness(
              engine: engine,
              initialItems: const ['a', 'b', 'c'],
              onReorderObserved: (o, n) => reorders.add((o, n)),
              onBuildItem: (id, node, ctx) {
                nodes[id] = node;
                contexts[id] = ctx;
              },
            ),
          ),
        );
        await advanceMs(16);

        expect(contexts['a']!.state, equals(const IdleReorder()));
        expect(contexts['a']!.isLifted, isFalse);

        final decoratedFinderA = find.ancestor(
          of: find.byKey(const ValueKey<String>('tile-a')),
          matching: find.byType(DecoratedBox),
        );
        final idleBox =
            tester.widget<DecoratedBox>(decoratedFinderA.first).decoration
                as BoxDecoration;
        expect(idleBox.boxShadow, isNull);

        // Press and hold past longPressDelay (500ms).
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey<String>('tile-a'))),
        );
        await advanceMs(550);

        expect(
          contexts['a']!.state,
          equals(const LiftedReorder(key: 'a', index: 0)),
        );
        expect(contexts['a']!.isLifted, isTrue);
        expect(contexts['b']!.isLifted, isFalse);

        final liftedBox =
            tester.widget<DecoratedBox>(decoratedFinderA.first).decoration
                as BoxDecoration;
        expect(liftedBox.boxShadow, equals(GerakReorder.defaultLiftShadows));

        // Let lift spring progress toward 1.04.
        await advanceMs(240);
        expect(nodes['a']!.pose['scale'], closeTo(1.04, 0.01));

        // Release without dragging -> DroppingReorder -> IdleReorder, no onReorder.
        await gesture.up();
        await advanceMs(16);
        expect(
          contexts['a']!.state,
          equals(const DroppingReorder(key: 'a', fromIndex: 0, toIndex: 0)),
        );

        await advanceMs(500);
        expect(contexts['a']!.state, equals(const IdleReorder()));
        expect(nodes['a']!.pose['scale'], closeTo(1.0, 0.01));
        expect(reorders, isEmpty);

        // Reduced motion keeps scale at 1.0 while still lifting and showing shadow.
        await tester.pumpWidget(
          _host(
            _ReorderHarness(
              key: const ValueKey<String>('reduced'),
              engine: engine,
              initialItems: const ['a', 'b'],
              reduced: true,
              onBuildItem: (id, node, ctx) {
                nodes[id] = node;
                contexts[id] = ctx;
              },
            ),
          ),
        );
        await advanceMs(16);

        final reducedGesture = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey<String>('tile-a'))),
        );
        await advanceMs(600);

        expect(
          contexts['a']!.state,
          equals(const LiftedReorder(key: 'a', index: 0)),
        );
        expect(nodes['a']!.pose['scale'], equals(1.0));
        await reducedGesture.up();
        await advanceMs(32);
        expect(contexts['a']!.state, equals(const IdleReorder()));
      },
    );

    testWidgets(
      'vertical drag shifts siblings aside, commits onReorder with exact indices, and returns to IdleReorder',
      (tester) async {
        var elapsed = 0.0;
        final clock = FrameClock(now: () => elapsed);
        final engine = createEngine<Object?>(
          clock: clock,
          writer: WidgetWriter(),
        );
        addTearDown(() {
          engine.dispose();
          clock.stop();
        });

        Future<void> advanceMs(int ms) async {
          const step = 16;
          var remaining = ms;
          while (remaining > 0) {
            final chunk = remaining < step ? remaining : step;
            elapsed += chunk;
            await tester.pump(Duration(milliseconds: chunk));
            remaining -= chunk;
          }
        }

        final harnessKey = GlobalKey<_ReorderHarnessState>();
        final nodes = <String, GerakNode>{};
        final contexts = <String, ReorderItemContext>{};
        final reorders = <(int, int)>[];

        await tester.pumpWidget(
          _host(
            _ReorderHarness(
              key: harnessKey,
              engine: engine,
              initialItems: const ['a', 'b', 'c'],
              longPressDelay: const Duration(milliseconds: 200),
              onReorderObserved: (oldIndex, newIndex) =>
                  reorders.add((oldIndex, newIndex)),
              onBuildItem: (id, node, ctx) {
                nodes[id] = node;
                contexts[id] = ctx;
              },
            ),
          ),
        );
        await advanceMs(16);

        // Long-press item 'a' (index 0, center y = 20) and drag past 'b' (mid y = 60).
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey<String>('tile-a'))),
        );
        await advanceMs(240);
        expect(
          contexts['a']!.state,
          equals(const LiftedReorder(key: 'a', index: 0)),
        );

        for (var i = 0; i < 6; i += 1) {
          await gesture.moveBy(const Offset(0, 10));
          await advanceMs(16);
        }

        expect(contexts['a']!.state, isA<DraggingReorder>());
        final dragging = contexts['a']!.state as DraggingReorder;
        expect(dragging.key, equals('a'));
        expect(dragging.fromIndex, equals(0));
        expect(dragging.targetIndex, equals(1));
        expect(dragging.offset, closeTo(60, 0.5));

        // Let sibling 'b' spring upward toward -40.
        await advanceMs(160);
        expect(nodes['b']!.pose['y'], lessThan(-25));
        expect(nodes['c']!.pose['y'], closeTo(0, 1e-6));

        // Release and wait for drop spring to commit.
        await gesture.up();
        await advanceMs(16);
        expect(
          contexts['a']!.state,
          equals(const DroppingReorder(key: 'a', fromIndex: 0, toIndex: 1)),
        );

        await advanceMs(600);
        expect(reorders, equals([(0, 1)]));
        expect(harnessKey.currentState!.items, equals(['b', 'a', 'c']));
        expect(contexts['a']!.state, equals(const IdleReorder()));
        expect(
          tester.getCenter(find.byKey(const ValueKey<String>('tile-b'))),
          equals(const Offset(60, 20)),
        );
        expect(
          tester.getCenter(find.byKey(const ValueKey<String>('tile-a'))),
          equals(const Offset(60, 60)),
        );
      },
    );

    testWidgets(
      'horizontal drag shifts siblings horizontally and commits onReorder',
      (tester) async {
        var elapsed = 0.0;
        final clock = FrameClock(now: () => elapsed);
        final engine = createEngine<Object?>(
          clock: clock,
          writer: WidgetWriter(),
        );
        addTearDown(() {
          engine.dispose();
          clock.stop();
        });

        Future<void> advanceMs(int ms) async {
          const step = 16;
          var remaining = ms;
          while (remaining > 0) {
            final chunk = remaining < step ? remaining : step;
            elapsed += chunk;
            await tester.pump(Duration(milliseconds: chunk));
            remaining -= chunk;
          }
        }

        final harnessKey = GlobalKey<_ReorderHarnessState>();
        final nodes = <String, GerakNode>{};
        final contexts = <String, ReorderItemContext>{};
        final reorders = <(int, int)>[];

        await tester.pumpWidget(
          _host(
            _ReorderHarness(
              key: harnessKey,
              engine: engine,
              initialItems: const ['a', 'b', 'c'],
              scrollDirection: Axis.horizontal,
              itemWidth: 60,
              itemHeight: 40,
              longPressDelay: const Duration(milliseconds: 200),
              onReorderObserved: (oldIndex, newIndex) =>
                  reorders.add((oldIndex, newIndex)),
              onBuildItem: (id, node, ctx) {
                nodes[id] = node;
                contexts[id] = ctx;
              },
            ),
          ),
        );
        await advanceMs(16);

        // Long-press 'c' (index 2, center x = 150) and drag left past 'b' and 'a'.
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey<String>('tile-c'))),
        );
        await advanceMs(240);

        for (var i = 0; i < 14; i += 1) {
          await gesture.moveBy(const Offset(-10, 0));
          await advanceMs(16);
        }

        final dragging = contexts['c']!.state as DraggingReorder;
        expect(dragging.fromIndex, equals(2));
        expect(dragging.targetIndex, equals(0));

        await advanceMs(160);
        expect(nodes['a']!.pose['x'], greaterThan(40));
        expect(nodes['b']!.pose['x'], greaterThan(40));

        await gesture.up();
        await advanceMs(600);

        expect(reorders, equals([(2, 0)]));
        expect(harnessKey.currentState!.items, equals(['c', 'a', 'b']));
        expect(contexts['c']!.state, equals(const IdleReorder()));
      },
    );

    testWidgets(
      'reduced motion drag snaps drop cleanly while still firing onReorder',
      (tester) async {
        final clock = ManualClock();
        final engine = createEngine<Object?>(
          clock: clock,
          writer: WidgetWriter(),
          policy: MotionPolicy.reduced,
        );
        addTearDown(engine.dispose);

        final harnessKey = GlobalKey<_ReorderHarnessState>();
        final reorders = <(int, int)>[];

        await tester.pumpWidget(
          _host(
            _ReorderHarness(
              key: harnessKey,
              engine: engine,
              initialItems: const ['a', 'b', 'c'],
              longPressDelay: const Duration(milliseconds: 200),
              onReorderObserved: (oldIndex, newIndex) =>
                  reorders.add((oldIndex, newIndex)),
            ),
          ),
        );
        await tester.pump();

        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey<String>('tile-a'))),
        );
        await tester.pump(const Duration(milliseconds: 250));
        await gesture.moveBy(const Offset(0, 55));
        await tester.pump();
        await gesture.up();
        await tester.pump();

        expect(reorders, equals([(0, 1)]));
        expect(harnessKey.currentState!.items, equals(['b', 'a', 'c']));
      },
    );

    testWidgets(
      'edge auto-scroll scrolls forward near bottom edge and stops cleanly on release',
      (tester) async {
        var elapsed = 0.0;
        final clock = FrameClock(now: () => elapsed);
        final engine = createEngine<Object?>(
          clock: clock,
          writer: WidgetWriter(),
        );
        final scrollController = ScrollController();
        addTearDown(() {
          scrollController.dispose();
          engine.dispose();
          clock.stop();
        });

        Future<void> advanceMs(int ms) async {
          const step = 16;
          var remaining = ms;
          while (remaining > 0) {
            final chunk = remaining < step ? remaining : step;
            elapsed += chunk;
            await tester.pump(Duration(milliseconds: chunk));
            remaining -= chunk;
          }
        }

        final items = List<String>.generate(15, (i) => 'item-$i');

        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 200,
              height: 200,
              child: SingleChildScrollView(
                controller: scrollController,
                child: _ReorderHarness(
                  engine: engine,
                  initialItems: items,
                  scrollController: scrollController,
                  longPressDelay: const Duration(milliseconds: 200),
                  autoScrollEdgeExtent: 56,
                  autoScrollSpeed: 360,
                  itemWidth: 200,
                  itemHeight: 40,
                ),
              ),
            ),
          ),
        );
        await advanceMs(16);

        expect(scrollController.offset, equals(0));

        // Long-press item-0 (center y = 20) and drag into bottom edge zone (y = 185).
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey<String>('tile-item-0'))),
        );
        await advanceMs(240);

        await gesture.moveTo(const Offset(100, 185));
        await advanceMs(320);

        final scrolledOffset = scrollController.offset;
        expect(
          scrolledOffset,
          greaterThan(30),
          reason: 'dragging near bottom edge must auto-scroll forward',
        );

        // Release pointer: auto-scroll must stop immediately.
        await gesture.up();
        await advanceMs(16);
        final offsetAtRelease = scrollController.offset;

        await advanceMs(400);
        expect(scrollController.offset, closeTo(offsetAtRelease, 1e-6));
      },
    );

    testWidgets(
      'WCAG 2.5.7 custom semantics actions and ReorderItemContext controls reorder without drag',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final clock = ManualClock();
        final engine = createEngine<Object?>(
          clock: clock,
          writer: WidgetWriter(),
        );
        addTearDown(engine.dispose);

        try {
          final harnessKey = GlobalKey<_ReorderHarnessState>();
          final contexts = <String, ReorderItemContext>{};
          final reorders = <(int, int)>[];

          await tester.pumpWidget(
            _host(
              _ReorderHarness(
                key: harnessKey,
                engine: engine,
                initialItems: const ['a', 'b', 'c'],
                itemLabel: (id) => 'Task ${id.toUpperCase()}',
                onReorderObserved: (oldIndex, newIndex) =>
                    reorders.add((oldIndex, newIndex)),
                onBuildItem: (id, _, ctx) => contexts[id] = ctx,
              ),
            ),
          );
          await tester.pump();

          // Check ReorderItemContext moveUp/moveDown availability.
          expect(contexts['a']!.moveUp, isNull);
          expect(contexts['a']!.moveDown, isNotNull);
          expect(contexts['b']!.moveUp, isNotNull);
          expect(contexts['b']!.moveDown, isNotNull);
          expect(contexts['c']!.moveUp, isNotNull);
          expect(contexts['c']!.moveDown, isNull);

          // Check WCAG 2.5.7 custom semantics actions for first, middle, last items.
          final nodeA = _itemSemanticsNode(tester, 'a');
          final nodeB = _itemSemanticsNode(tester, 'b');
          final nodeC = _itemSemanticsNode(tester, 'c');

          final actionsA = _customActionsOf(nodeA);
          final actionsB = _customActionsOf(nodeB);
          final actionsC = _customActionsOf(nodeC);

          expect(actionsA.map((a) => a.$2), equals(['Move Task A down']));
          expect(
            actionsB.map((a) => a.$2),
            equals(['Move Task B up', 'Move Task B down']),
          );
          expect(actionsC.map((a) => a.$2), equals(['Move Task C up']));

          // Invoke move-down semantics action on first item ('a').
          final semanticsOwner = tester
              .renderObject(find.byKey(const ValueKey<String>('tile-a')))
              .owner!
              .semanticsOwner!;
          semanticsOwner.performAction(
            nodeA.id,
            SemanticsAction.customAction,
            actionsA.single.$1,
          );
          await tester.pump();

          expect(reorders, equals([(0, 1)]));
          expect(harnessKey.currentState!.items, equals(['b', 'a', 'c']));

          // Invoke move-up semantics action on last item ('c').
          final updatedNodeC = _itemSemanticsNode(tester, 'c');
          final updatedActionsC = _customActionsOf(updatedNodeC);
          expect(updatedActionsC.map((a) => a.$2), equals(['Move Task C up']));

          semanticsOwner.performAction(
            updatedNodeC.id,
            SemanticsAction.customAction,
            updatedActionsC.single.$1,
          );
          await tester.pump();

          expect(reorders, equals([(0, 1), (2, 1)]));
          expect(harnessKey.currentState!.items, equals(['b', 'c', 'a']));

          // Exercise ReorderItemContext.moveUp, moveDown, and moveTo (including clamping & no-op).
          contexts['c']!.moveUp!();
          await tester.pump();
          expect(harnessKey.currentState!.items, equals(['c', 'b', 'a']));

          contexts['c']!.moveDown!();
          await tester.pump();
          expect(harnessKey.currentState!.items, equals(['b', 'c', 'a']));

          // moveTo same index is a no-op.
          final countBeforeNoOp = reorders.length;
          contexts['c']!.moveTo(1);
          await tester.pump();
          expect(reorders.length, equals(countBeforeNoOp));

          // moveTo clamps out-of-range indices safely.
          contexts['b']!.moveTo(99);
          await tester.pump();
          expect(reorders.last, equals((0, 2)));
          expect(harnessKey.currentState!.items, equals(['c', 'a', 'b']));

          contexts['b']!.moveTo(-5);
          await tester.pump();
          expect(reorders.last, equals((2, 0)));
          expect(harnessKey.currentState!.items, equals(['b', 'c', 'a']));

          // Verify horizontal default labels without itemLabel ('Move left' / 'Move right').
          await tester.pumpWidget(
            _host(
              _ReorderHarness(
                key: const ValueKey<String>('horizontal-semantics'),
                engine: engine,
                initialItems: const ['x', 'y'],
                scrollDirection: Axis.horizontal,
              ),
            ),
          );
          await tester.pump();

          expect(
            _customActionsOf(_itemSemanticsNode(tester, 'x')).map((a) => a.$2),
            equals(['Move right']),
          );
          expect(
            _customActionsOf(_itemSemanticsNode(tester, 'y')).map((a) => a.$2),
            equals(['Move left']),
          );
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'defaults engine and policy from GerakStageScope and guards missing scope',
      (tester) async {
        final clock = ManualClock();
        final stage = GerakStage(clock: clock, policy: MotionPolicy.reduced);
        addTearDown(stage.dispose);

        final nodes = <String, GerakNode>{};
        final contexts = <String, ReorderItemContext>{};

        await tester.pumpWidget(
          _host(
            GerakStageScope(
              stage: stage,
              child: _ReorderHarness(
                initialItems: const ['a', 'b'],
                longPressDelay: const Duration(milliseconds: 200),
                onBuildItem: (id, node, ctx) {
                  nodes[id] = node;
                  contexts[id] = ctx;
                },
              ),
            ),
          ),
        );
        await tester.pump();

        // Reduced policy inherited from GerakStageScope keeps lift scale at 1.0.
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey<String>('tile-a'))),
        );
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          contexts['a']!.state,
          equals(const LiftedReorder(key: 'a', index: 0)),
        );
        expect(nodes['a']!.pose['scale'], equals(1.0));
        await gesture.up();
        await tester.pump();

        // Omitting engine outside GerakStageScope throws FlutterError cleanly.
        await tester.pumpWidget(
          _host(
            GerakReorder<String>(
              items: const ['a'],
              itemKey: (id) => id,
              onReorder: (_, _) {},
              builder: (_, id, _, _) => _tile(id: id),
            ),
          ),
        );
        expect(
          tester.takeException(),
          isA<FlutterError>().having(
            (e) => e.message,
            'message',
            equals('GerakStageScope.of: no GerakStageScope above this context'),
          ),
        );
      },
    );

    testWidgets(
      'passes checkScene cleanly with zero jumps during drag-to-reorder and commit',
      (tester) async {
        final report = await checkScene(
          tester,
          () => const _ReorderScene(),
          SceneScript.parse('''
{
  "steps": [
    {"hold": {"key": "tile-a"}, "ms": 260, "by": [0, 64], "moveMs": 280},
    {"wait": 700}
  ],
  "settle": 1500
}
'''),
        );

        expect(report.clean, isTrue, reason: '$report');
        expect(report.errors, isEmpty, reason: '$report');
        expect(report.jumps, isEmpty, reason: '$report');
        expect(report.findings, isEmpty, reason: '$report');
        expect(report.moved, greaterThanOrEqualTo(2));
      },
    );

    testWidgets(
      'disposes safely mid-drag and mid-auto-scroll without errors or leaked nodes',
      (tester) async {
        var elapsed = 0.0;
        final clock = FrameClock(now: () => elapsed);
        final engine = createEngine<Object?>(
          clock: clock,
          writer: WidgetWriter(),
        );
        final scrollController = ScrollController();
        addTearDown(() {
          scrollController.dispose();
          engine.dispose();
          clock.stop();
        });

        Future<void> advanceMs(int ms) async {
          const step = 16;
          var remaining = ms;
          while (remaining > 0) {
            final chunk = remaining < step ? remaining : step;
            elapsed += chunk;
            await tester.pump(Duration(milliseconds: chunk));
            remaining -= chunk;
          }
        }

        final nodes = <String, GerakNode>{};
        final items = List<String>.generate(12, (i) => 'row-$i');

        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 200,
              height: 200,
              child: SingleChildScrollView(
                controller: scrollController,
                child: _ReorderHarness(
                  engine: engine,
                  initialItems: items,
                  scrollController: scrollController,
                  longPressDelay: const Duration(milliseconds: 200),
                  itemWidth: 200,
                  itemHeight: 40,
                  onBuildItem: (id, node, _) => nodes[id] = node,
                ),
              ),
            ),
          ),
        );
        await advanceMs(16);

        // Start drag and activate edge auto-scroll.
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey<String>('tile-row-0'))),
        );
        await advanceMs(240);
        await gesture.moveTo(const Offset(100, 185));
        await advanceMs(100);

        // Unmount GerakReorder right in the middle of dragging + auto-scrolling!
        await tester.pumpWidget(const SizedBox.shrink());
        await advanceMs(300);
        await gesture.up();
        await advanceMs(100);

        expect(tester.takeException(), isNull);
        expect(() => nodes['row-0']!.addListener(() {}), throwsFlutterError);
        expect(() => nodes['row-1']!.addListener(() {}), throwsFlutterError);
      },
    );

    testWidgets('paints lifted item above siblings during lift and drag', (
      tester,
    ) async {
      var elapsed = 0.0;
      final clock = FrameClock(now: () => elapsed);
      final engine = createEngine<Object?>(
        clock: clock,
        writer: WidgetWriter(),
      );
      addTearDown(() {
        engine.dispose();
        clock.stop();
      });

      Future<void> advanceMs(int ms) async {
        const step = 16;
        var remaining = ms;
        while (remaining > 0) {
          final chunk = remaining < step ? remaining : step;
          elapsed += chunk;
          await tester.pump(Duration(milliseconds: chunk));
          remaining -= chunk;
        }
      }

      List<String> compositedItemOrder() {
        final layerToId = <Layer, String>{};
        for (final id in const ['a', 'b', 'c']) {
          RenderObject? current = tester.renderObject(
            find.byKey(ValueKey<String>('tile-$id')),
          );
          while (current != null) {
            final layer = current.debugLayer;
            if (layer != null) {
              layerToId[layer] = id;
              break;
            }
            current = current.parent;
          }
        }
        final rootLayer = tester.binding.renderViews.first.debugLayer;
        final order = <String>[];
        void visit(Layer? layer) {
          if (layer == null) return;
          final id = layerToId[layer];
          if (id != null) order.add(id);
          if (layer is ContainerLayer) {
            var child = layer.firstChild;
            while (child != null) {
              visit(child);
              child = child.nextSibling;
            }
          }
        }

        visit(rootLayer);
        return order;
      }

      await tester.pumpWidget(
        _host(
          GerakReorder<String>(
            engine: engine,
            items: const ['a', 'b', 'c'],
            itemKey: (id) => id,
            longPressDelay: const Duration(milliseconds: 200),
            onReorder: (_, _) {},
            builder: (_, id, _, _) => _tile(id: id),
          ),
        ),
      );
      await advanceMs(16);

      // At rest, items composite in natural order: a, b, c.
      expect(compositedItemOrder(), equals(['a', 'b', 'c']));

      // Long-press 'a' (index 0): 'a' must now composite last (above 'b' and 'c').
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey<String>('tile-a'))),
      );
      await advanceMs(240);
      expect(compositedItemOrder(), equals(['b', 'c', 'a']));

      await gesture.up();
      await advanceMs(400);
      expect(compositedItemOrder(), equals(['a', 'b', 'c']));
    });
  });

  group('a reorder that saves before the list changes', () {
    late GerakStage stage;
    late List<String> items;
    late StateSetter rebuild;
    late Completer<void> saved;
    late int calls;
    final shown = <String, int>{};

    setUp(() {
      items = ['a', 'b', 'c'];
      calls = 0;
      shown.clear();
    });

    Future<void> pumpList(WidgetTester tester) async {
      saved = Completer<void>();
      stage = GerakStage();
      addTearDown(stage.dispose);
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return GerakReorder<String>(
                engine: stage.engine,
                items: items,
                itemKey: (id) => id,
                onReorder: (oldIndex, newIndex) {
                  calls += 1;
                  return saved.future;
                },
                builder: (_, id, _, row) {
                  shown[id] = row.shownIndex;
                  return _tile(id: id);
                },
              );
            },
          ),
        ),
      );
    }

    double topOf(WidgetTester tester, String id) =>
        tester.getTopLeft(find.byKey(ValueKey('tile-$id'))).dy;

    Future<void> frames(WidgetTester tester, int count) async {
      for (var i = 0; i < count; i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> dragToEnd(WidgetTester tester, String id) async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(ValueKey('tile-$id'))),
      );
      await tester.pump(const Duration(milliseconds: 600));
      for (var i = 0; i < 8; i += 1) {
        await gesture.moveBy(const Offset(0, 11));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await frames(tester, 60);
    }

    testWidgets('holds the item in its new slot until the save is done', (
      tester,
    ) async {
      await pumpList(tester);
      await dragToEnd(tester, 'a');
      expect(calls, 1);
      expect(topOf(tester, 'a'), closeTo(80, 0.5));
      expect(shown, {'a': 2, 'b': 0, 'c': 1});

      // No second reorder starts while the first one waits.
      await dragToEnd(tester, 'b');
      expect(calls, 1);

      rebuild(() => items = ['b', 'c', 'a']);
      saved.complete();
      for (var i = 0; i < 40; i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(topOf(tester, 'a'), closeTo(80, 0.5));
        expect(topOf(tester, 'b'), closeTo(0, 0.5));
        expect(shown, {'a': 2, 'b': 0, 'c': 1});
      }
    });

    testWidgets('springs back when the save ends without a change', (
      tester,
    ) async {
      await pumpList(tester);
      await dragToEnd(tester, 'a');
      expect(topOf(tester, 'a'), closeTo(80, 0.5));

      saved.complete();
      await frames(tester, 60);
      expect(topOf(tester, 'a'), closeTo(0, 0.5));
      expect(topOf(tester, 'b'), closeTo(40, 0.5));
      expect(shown, {'a': 0, 'b': 1, 'c': 2});
    });
  });

  testWidgets('shownIndex follows the drag, up and down, and the drop', (
    tester,
  ) async {
    final stage = GerakStage();
    addTearDown(stage.dispose);
    final index = <String, int>{};
    final shown = <String, int>{};
    await tester.pumpWidget(
      _host(
        _ReorderHarness(
          engine: stage.engine,
          initialItems: const ['a', 'b', 'c', 'd'],
          onBuildItem: (id, _, row) {
            index[id] = row.index;
            shown[id] = row.shownIndex;
          },
        ),
      ),
    );
    const atRest = {'a': 0, 'b': 1, 'c': 2, 'd': 3};
    expect(shown, atRest);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('tile-c'))),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(shown, atRest);
    await gesture.moveBy(const Offset(0, -80));
    await tester.pump(const Duration(milliseconds: 16));
    expect(shown, {'a': 1, 'b': 2, 'c': 0, 'd': 3});
    expect(index, atRest);
    await gesture.moveBy(const Offset(0, 120));
    await tester.pump(const Duration(milliseconds: 16));
    const moved = {'a': 0, 'b': 1, 'c': 3, 'd': 2};
    expect(shown, moved);
    await gesture.up();
    for (var i = 0; i < 80; i += 1) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(shown, moved);
    }
    expect(index, moved);
  });

  testWidgets('a row handed back as it was is not built again in a drag', (
    tester,
  ) async {
    final stage = GerakStage();
    addTearDown(stage.dispose);
    final rows = <String, (Object, Widget)>{};
    var builds = 0;
    await tester.pumpWidget(
      _host(
        GerakReorder<String>(
          engine: stage.engine,
          items: const ['a', 'b', 'c', 'd'],
          itemKey: (id) => id,
          onReorder: (_, _) {},
          builder: (_, id, _, row) {
            final shows = (id, row.shownIndex, row.isLifted);
            final kept = rows[id];
            if (kept != null && kept.$1 == shows) return kept.$2;
            final made = Builder(
              builder: (_) {
                builds += 1;
                return _tile(id: id, text: '${row.shownIndex + 1}');
              },
            );
            rows[id] = (shows, made);
            return made;
          },
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('tile-a'))),
    );
    await tester.pump(const Duration(milliseconds: 600));
    builds = 0;
    for (var i = 0; i < 10; i += 1) {
      await gesture.moveBy(const Offset(0, 1));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(builds, 0, reason: 'nothing a row shows has changed');
    await gesture.moveBy(const Offset(0, 34));
    await tester.pump(const Duration(milliseconds: 16));
    expect(builds, 2, reason: 'a and b change places');
    await gesture.up();
    await tester.pumpAndSettle();
  });

  group('a drop', () {
    late GerakStage stage;
    late List<String> items;
    late List<(int, int)> moves;
    late bool takesMoves;
    late StateSetter rebuild;

    Future<void> pumpList(WidgetTester tester) async {
      stage = GerakStage();
      addTearDown(stage.dispose);
      items = ['a', 'b', 'c'];
      moves = [];
      takesMoves = true;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return GerakReorder<String>(
                engine: stage.engine,
                items: items,
                itemKey: (id) => id,
                onReorder: (from, to) {
                  moves.add((from, to));
                  if (!takesMoves) return;
                  setState(() {
                    items = [...items];
                    items.insert(to, items.removeAt(from));
                  });
                },
                builder: (_, id, _, _) => _tile(id: id),
              );
            },
          ),
        ),
      );
    }

    double topOf(WidgetTester tester, String id) =>
        tester.getTopLeft(find.byKey(ValueKey('tile-$id'))).dy;

    /// Drags a to [by] px down, a little every frame, and lets go.
    Future<void> drop(WidgetTester tester, {double by = 88}) async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('tile-a'))),
      );
      await tester.pump(const Duration(milliseconds: 600));
      for (var i = 0; i < 8; i += 1) {
        await gesture.moveBy(Offset(0, by / 8));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
    }

    testWidgets('tells of the move at once, and the item glides on', (
      tester,
    ) async {
      await pumpList(tester);
      await drop(tester);
      expect(moves, [(0, 2)]);

      final last = {for (final id in items) id: topOf(tester, id)};
      expect(last['a'], greaterThan(82));
      for (var i = 0; i < 60; i += 1) {
        await tester.pump(const Duration(milliseconds: 16));
        for (final id in items) {
          final top = topOf(tester, id);
          expect(
            (top - last[id]!).abs(),
            lessThan(12),
            reason: '$id, frame $i',
          );
          last[id] = top;
        }
      }
      expect(items, ['b', 'c', 'a']);
      expect(topOf(tester, 'b'), closeTo(0, 0.5));
      expect(topOf(tester, 'c'), closeTo(40, 0.5));
      expect(topOf(tester, 'a'), closeTo(80, 0.5));
    });

    testWidgets('is kept when the list goes away right after it', (
      tester,
    ) async {
      await pumpList(tester);
      await drop(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(items, ['b', 'c', 'a']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('that the list does not take springs back', (tester) async {
      await pumpList(tester);
      takesMoves = false;
      await drop(tester);
      expect(moves, [(0, 2)]);
      await tester.pumpAndSettle();
      expect(topOf(tester, 'a'), closeTo(0, 0.5));
      expect(topOf(tester, 'b'), closeTo(40, 0.5));
      await drop(tester);
      expect(moves, hasLength(2), reason: 'a new drag starts once it is back');
    });

    testWidgets('still gliding does not jump when another item leaves', (
      tester,
    ) async {
      await pumpList(tester);
      await drop(tester);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      final before = topOf(tester, 'a');
      rebuild(() => items = ['c', 'a']);
      await tester.pump();
      expect(topOf(tester, 'a'), closeTo(before, 12));
      await tester.pumpAndSettle();
      expect(topOf(tester, 'c'), closeTo(0, 0.5));
      expect(topOf(tester, 'a'), closeTo(40, 0.5));
    });
  });

  for (final policy in [MotionPolicy.full, MotionPolicy.reduced]) {
    testWidgets('an item taken off the list leaves cleanly (${policy.name})', (
      tester,
    ) async {
      final stage = GerakStage();
      addTearDown(stage.dispose);
      stage.engine.policy = policy;
      Widget list(List<String> items) => Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: GerakReorder<String>(
            engine: stage.engine,
            items: items,
            itemKey: (id) => id,
            onReorder: (_, _) {},
            builder: (_, id, _, _) => _tile(id: id, width: 160, height: 48),
          ),
        ),
      );
      await tester.pumpWidget(list(const ['a', 'b', 'c']));
      await tester.pumpWidget(list(const ['b', 'c']));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('tile-a')), findsNothing);
      expect(tester.getTopLeft(find.byKey(const ValueKey('tile-b'))).dy, 0);
    });
  }
}
