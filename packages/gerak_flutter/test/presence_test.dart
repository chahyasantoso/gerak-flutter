import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(alignment: Alignment.topLeft, child: child),
);

Widget _itemTile({
  required String id,
  String? label,
  double height = 40,
  VoidCallback? onTap,
}) => Semantics(
  button: onTap != null,
  label: label ?? 'Item $id',
  excludeSemantics: true,
  child: GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: SizedBox(
      key: ValueKey<String>('tile-$id'),
      width: 120,
      height: height,
      child: Text(label ?? id),
    ),
  ),
);

class _PresenceHarness extends StatefulWidget {
  final Engine<Object?>? engine;
  final List<String> initialItems;
  final PresenceMoveRunner? enter;
  final PresenceMoveRunner? exit;
  final double staggerMs;
  final bool animateInitial;
  final PresenceItemBuilder<String> builder;
  final PresenceItemBuilder<String>? leavingBuilder;

  const _PresenceHarness({
    super.key,
    this.engine,
    required this.initialItems,
    this.enter,
    this.exit,
    this.staggerMs = 0,
    this.animateInitial = false,
    required this.builder,
    this.leavingBuilder,
  });

  @override
  State<_PresenceHarness> createState() => _PresenceHarnessState();
}

class _PresenceHarnessState extends State<_PresenceHarness> {
  late List<String> items = [...widget.initialItems];

  void setItems(List<String> next) => setState(() => items = [...next]);

  @override
  Widget build(BuildContext context) => GerakPresence<String>(
    engine: widget.engine,
    items: items,
    itemKey: (id) => id,
    enter: widget.enter,
    exit: widget.exit,
    staggerMs: widget.staggerMs,
    animateInitial: widget.animateInitial,
    builder: widget.builder,
    leavingBuilder: widget.leavingBuilder,
    layout: (children) =>
        Column(mainAxisSize: MainAxisSize.min, children: children),
  );
}

class _SliverPresenceHarness extends StatefulWidget {
  final Engine<Object?>? engine;
  final List<String> initialItems;
  final PresenceMoveRunner? enter;
  final PresenceMoveRunner? exit;
  final double staggerMs;
  final double viewportHeight;
  final ScrollController? controller;
  final PresenceItemBuilder<String> builder;

  const _SliverPresenceHarness({
    super.key,
    this.engine,
    required this.initialItems,
    this.enter,
    this.exit,
    this.staggerMs = 0,
    this.viewportHeight = 200,
    this.controller,
    required this.builder,
  });

  @override
  State<_SliverPresenceHarness> createState() => _SliverPresenceHarnessState();
}

class _SliverPresenceHarnessState extends State<_SliverPresenceHarness> {
  late List<String> items = [...widget.initialItems];

  void setItems(List<String> next) => setState(() => items = [...next]);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 200,
    height: widget.viewportHeight,
    child: CustomScrollView(
      controller: widget.controller,
      scrollCacheExtent: const ScrollCacheExtent.pixels(0),
      slivers: [
        SliverGerakPresence<String>(
          engine: widget.engine,
          items: items,
          itemKey: (id) => id,
          enter: widget.enter,
          exit: widget.exit,
          staggerMs: widget.staggerMs,
          builder: widget.builder,
        ),
      ],
    ),
  );
}

class _PresenceScene extends StatefulWidget {
  const _PresenceScene();

  @override
  State<_PresenceScene> createState() => _PresenceSceneState();
}

class _PresenceSceneState extends State<_PresenceScene> {
  final GerakStage _stage = GerakStage();
  List<String> _items = ['a', 'b', 'c'];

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
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    key: const ValueKey<String>('remove-first'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() {
                      if (_items.isNotEmpty) {
                        _items = _items.sublist(1);
                      }
                    }),
                    child: const SizedBox(
                      width: 80,
                      height: 32,
                      child: Text('Remove'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  GestureDetector(
                    key: const ValueKey<String>('add-item'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() {
                      _items = [..._items, 'd'];
                    }),
                    child: const SizedBox(
                      width: 80,
                      height: 32,
                      child: Text('Add'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              GerakPresence<String>(
                items: _items,
                itemKey: (id) => id,
                layout: (children) =>
                    Column(mainAxisSize: MainAxisSize.min, children: children),
                builder: (_, id, _) => SizedBox(
                  width: 120,
                  height: 40,
                  child: ColoredBox(
                    color: const Color(0xFF336699),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(id),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  group(PresenceItemState, () {
    test('supports exhaustive switch and accurate isLeaving / isActive', () {
      const states = <PresenceItemState>[
        EnteringPresence(),
        PresentPresence(),
        LeavingPresence(),
      ];

      final labels = <String>[
        for (final state in states)
          switch (state) {
            EnteringPresence() => 'entering',
            PresentPresence() => 'present',
            LeavingPresence() => 'leaving',
          },
      ];
      expect(labels, equals(['entering', 'present', 'leaving']));

      expect(const EnteringPresence().isActive, isTrue);
      expect(const EnteringPresence().isLeaving, isFalse);

      expect(const PresentPresence().isActive, isTrue);
      expect(const PresentPresence().isLeaving, isFalse);

      expect(const LeavingPresence().isActive, isFalse);
      expect(const LeavingPresence().isLeaving, isTrue);

      expect(EnteringPresence(), equals(const EnteringPresence()));
      expect(PresentPresence(), equals(const PresentPresence()));
      expect(LeavingPresence(), equals(const LeavingPresence()));
      expect(const EnteringPresence(), isNot(equals(const PresentPresence())));
    });
  });

  group(GerakPresence, () {
    testWidgets(
      'initial mount stands at rest when animateInitial is false and animates when true',
      (tester) async {
        final clock = ManualClock();
        final engine = createEngine<Object?>(
          clock: clock,
          writer: WidgetWriter(),
        );
        addTearDown(engine.dispose);

        final restNodes = <String, GerakNode>{};
        await tester.pumpWidget(
          _host(
            _PresenceHarness(
              engine: engine,
              initialItems: const ['a', 'b'],
              builder: (_, id, node) {
                restNodes[id] = node;
                return _itemTile(id: id);
              },
            ),
          ),
        );

        expect(restNodes['a']!.opacity, equals(1));
        expect(restNodes['a']!.pose['y'] ?? 0, equals(0));
        expect(restNodes['b']!.opacity, equals(1));

        final animatedNodes = <String, GerakNode>{};
        final cues = <PresenceCue>[];
        await tester.pumpWidget(
          _host(
            _PresenceHarness(
              key: const ValueKey<String>('animated'),
              engine: engine,
              initialItems: const ['x', 'y'],
              animateInitial: true,
              staggerMs: 40,
              enter: (el, cue) {
                cues.add(cue);
                el.run(
                  easeTo,
                  const EaseToParams(to: {'y': 0, 'opacity': 1}, ms: 200),
                );
              },
              builder: (_, id, node) {
                animatedNodes[id] = node;
                return _itemTile(id: id);
              },
            ),
          ),
        );

        expect(
          cues,
          equals([
            const PresenceCue(index: 0, stagger: 0, calm: false),
            const PresenceCue(index: 1, stagger: 40, calm: false),
          ]),
        );
        expect(animatedNodes['x']!.opacity, equals(0));
        expect(animatedNodes['x']!.pose['y'], equals(16));

        clock.step(100);
        await tester.pump();
        expect(animatedNodes['x']!.opacity, greaterThan(0.1));
        expect(animatedNodes['x']!.opacity, lessThan(0.95));

        clock.step(150);
        await tester.pump();
        expect(animatedNodes['x']!.opacity, closeTo(1, 1e-6));
        expect(animatedNodes['x']!.pose['y'], closeTo(0, 1e-6));
      },
    );

    testWidgets(
      'adding items invokes enter with PresenceCue(index, stagger, calm)',
      (tester) async {
        final clock = ManualClock();
        final engine = createEngine<Object?>(
          clock: clock,
          writer: WidgetWriter(),
        );
        addTearDown(engine.dispose);

        final key = GlobalKey<_PresenceHarnessState>();
        final cues = <PresenceCue>[];

        await tester.pumpWidget(
          _host(
            _PresenceHarness(
              key: key,
              engine: engine,
              initialItems: const ['a'],
              staggerMs: 35,
              enter: (el, cue) {
                cues.add(cue);
                el.run(
                  easeTo,
                  const EaseToParams(to: {'y': 0, 'opacity': 1}, ms: 200),
                );
              },
              builder: (_, id, _) => _itemTile(id: id),
            ),
          ),
        );
        expect(cues, isEmpty);

        key.currentState!.setItems(const ['a', 'b', 'c']);
        await tester.pump();

        expect(
          cues,
          equals([
            const PresenceCue(index: 1, stagger: 0, calm: false),
            const PresenceCue(index: 2, stagger: 35, calm: false),
          ]),
        );
      },
    );

    testWidgets(
      'removing an item hoists it out of flow, gates semantics and taps, disposes its node on exit end, and glides surviving siblings immediately',
      (tester) async {
        final semantics = tester.ensureSemantics();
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

        try {
          Future<void> frame() async {
            elapsed += 16;
            await tester.pump(const Duration(milliseconds: 16));
          }

          final key = GlobalKey<_PresenceHarnessState>();
          final nodes = <String, GerakNode>{};
          final taps = <String, int>{'a': 0, 'b': 0, 'c': 0};
          final leavingBuilt = <String>[];

          await tester.pumpWidget(
            _host(
              _PresenceHarness(
                key: key,
                engine: engine,
                initialItems: const ['a', 'b', 'c'],
                exit: (el, _) => el.removeWith(
                  easeTo,
                  const EaseToParams(to: {'opacity': 0}, ms: 400),
                ),
                builder: (_, id, node) {
                  nodes[id] = node;
                  return _itemTile(
                    id: id,
                    onTap: () => taps[id] = (taps[id] ?? 0) + 1,
                  );
                },
                leavingBuilder: (_, id, node) {
                  leavingBuilt.add(id);
                  return _itemTile(
                    id: id,
                    onTap: () => taps[id] = (taps[id] ?? 0) + 1,
                  );
                },
              ),
            ),
          );
          await frame();

          expect(find.semantics.byLabel('Item a'), findsOne);
          expect(
            tester.getCenter(find.byKey(const ValueKey<String>('tile-b'))),
            equals(const Offset(60, 60)),
          );

          // Remove 'a' (index 0): hoisted at (0,0..120,40), 'b' & 'c' immediately
          // reclaim layout space and start gliding while 'a' exits over 400ms.
          key.currentState!.setItems(const ['b', 'c']);
          await frame();

          final nodeA = nodes['a']!;
          final nodeB = nodes['b']!;

          expect(leavingBuilt, contains('a'));
          expect(find.byKey(const ValueKey<String>('tile-a')), findsOneWidget);
          expect(nodeA.state, equals(NodeState.leaving));

          // Leaving item is excluded from semantics and ignores taps immediately.
          expect(find.semantics.byLabel('Item a'), findsNothing);
          await tester.tapAt(const Offset(60, 20));
          expect(taps['a'], equals(0));

          // On the removal frame, 'b' stays visually near its old center (60, 60)
          // thanks to relayout (no jump!).
          expect(
            (tester.getCenter(find.byKey(const ValueKey<String>('tile-b'))) -
                    const Offset(60, 60))
                .distance,
            lessThan(1),
          );

          // Advance ~96ms (well before 'a' finishes its 400ms exit!).
          for (var i = 0; i < 6; i += 1) {
            await frame();
          }

          // 'a' is STILL visible mid-exit, while 'b' has ALREADY glided upward!
          expect(find.byKey(const ValueKey<String>('tile-a')), findsOneWidget);
          expect(nodeA.opacity, greaterThan(0.2));
          final bMidY = tester
              .getCenter(find.byKey(const ValueKey<String>('tile-b')))
              .dy;
          expect(
            bMidY,
            lessThan(55),
            reason: 'sibling b must glide immediately while a is still exiting',
          );
          expect(bMidY, greaterThan(22));
          expect(place(nodeB), equals(const Offset(60, 20)));

          // Advance until exit and spring glide complete.
          for (var i = 0; i < 60; i += 1) {
            await frame();
          }

          // 'a' is removed from the widget tree and its GerakNode is disposed.
          expect(find.byKey(const ValueKey<String>('tile-a')), findsNothing);
          expect(() => nodeA.addListener(() {}), throwsFlutterError);
          expect(
            (tester.getCenter(find.byKey(const ValueKey<String>('tile-b'))) -
                    const Offset(60, 20))
                .distance,
            lessThan(0.5),
          );
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      're-adding a key mid-exit cleanly cancels leaving entry and re-enters from last pose',
      (tester) async {
        final clock = ManualClock();
        final engine = createEngine<Object?>(
          clock: clock,
          writer: WidgetWriter(),
        );
        addTearDown(engine.dispose);

        final key = GlobalKey<_PresenceHarnessState>();
        final nodes = <String, List<GerakNode>>{};

        await tester.pumpWidget(
          _host(
            _PresenceHarness(
              key: key,
              engine: engine,
              initialItems: const ['a', 'b'],
              exit: (el, _) => el.removeWith(
                easeTo,
                const EaseToParams(to: {'opacity': 0}, ms: 300),
              ),
              builder: (_, id, node) {
                (nodes[id] ??= []).add(node);
                return _itemTile(id: id);
              },
            ),
          ),
        );

        final firstNodeB = nodes['b']!.last;

        // Remove 'b' and advance halfway through its exit.
        key.currentState!.setItems(const ['a']);
        await tester.pump();
        clock.step(150);
        await tester.pump();

        final midOpacity = firstNodeB.opacity;
        expect(midOpacity, greaterThan(0.1));
        expect(midOpacity, lessThan(0.9));

        // Re-add 'b' while still exiting!
        key.currentState!.setItems(const ['a', 'b']);
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey<String>('tile-b')), findsOneWidget);

        final reenteredNodeB = nodes['b']!.last;
        expect(identical(reenteredNodeB, firstNodeB), isFalse);
        expect(reenteredNodeB.opacity, closeTo(midOpacity, 0.05));

        // Advance clock: old node is cleanly disposed, new node reaches opacity 1.
        clock.step(300);
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(() => firstNodeB.addListener(() {}), throwsFlutterError);
        expect(reenteredNodeB.opacity, closeTo(1, 1e-6));
        expect(find.byKey(const ValueKey<String>('tile-b')), findsOneWidget);
      },
    );

    testWidgets(
      'defaults engine and calm from GerakStageScope and guards missing scope',
      (tester) async {
        final clock = ManualClock();
        final stage = GerakStage(clock: clock, policy: MotionPolicy.reduced);
        addTearDown(stage.dispose);

        final key = GlobalKey<_PresenceHarnessState>();
        final cues = <PresenceCue>[];

        await tester.pumpWidget(
          _host(
            GerakStageScope(
              stage: stage,
              child: _PresenceHarness(
                key: key,
                initialItems: const ['a'],
                enter: (el, cue) {
                  cues.add(cue);
                  el.run(
                    easeTo,
                    EaseToParams(
                      to: const {'y': 0, 'opacity': 1},
                      ms: cue.calm ? 1 : 220,
                    ),
                  );
                },
                builder: (_, id, _) => _itemTile(id: id),
              ),
            ),
          ),
        );

        key.currentState!.setItems(const ['a', 'b']);
        await tester.pump();

        expect(
          cues,
          equals([const PresenceCue(index: 1, stagger: 0, calm: true)]),
        );

        // Omitting engine outside GerakStageScope throws FlutterError cleanly.
        await tester.pumpWidget(
          _host(
            GerakPresence<String>(
              items: const ['a'],
              itemKey: (id) => id,
              layout: (children) => Column(children: children),
              builder: (_, id, _) => _itemTile(id: id),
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

    testWidgets('passes checkScene cleanly with zero jumps on remove and add', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => const _PresenceScene(),
        SceneScript.parse('''
{
  "steps": [
    {"tap": {"key": "remove-first"}},
    {"wait": 700},
    {"tap": {"key": "add-item"}},
    {"wait": 400}
  ],
  "settle": 1500
}
'''),
      );

      expect(report.clean, isTrue, reason: '$report');
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.jumps, isEmpty, reason: '$report');
      expect(report.findings, isEmpty, reason: '$report');
      expect(report.moved, greaterThanOrEqualTo(3));
    });

    testWidgets('disposes cleanly mid-exit without write or setState errors', (
      tester,
    ) async {
      final clock = ManualClock();
      final engine = createEngine<Object?>(
        clock: clock,
        writer: WidgetWriter(),
      );
      addTearDown(engine.dispose);

      final key = GlobalKey<_PresenceHarnessState>();
      final nodes = <String, GerakNode>{};

      await tester.pumpWidget(
        _host(
          _PresenceHarness(
            key: key,
            engine: engine,
            initialItems: const ['a', 'b'],
            exit: (el, _) => el.removeWith(
              easeTo,
              const EaseToParams(to: {'opacity': 0}, ms: 400),
            ),
            builder: (_, id, node) {
              nodes[id] = node;
              return _itemTile(id: id);
            },
          ),
        ),
      );

      key.currentState!.setItems(const ['b']);
      await tester.pump();
      clock.step(50);
      await tester.pump();

      // Unmount entire GerakPresence while 'a' is mid-exit.
      await tester.pumpWidget(const SizedBox.shrink());
      clock.step(100);
      await tester.pump();
      clock.step(400);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(() => nodes['a']!.addListener(() {}), throwsFlutterError);
      expect(() => nodes['b']!.addListener(() {}), throwsFlutterError);
    });

    testWidgets(
      'updates existing item payload in place without recreating node',
      (tester) async {
        final clock = ManualClock();
        final engine = createEngine<Object?>(
          clock: clock,
          writer: WidgetWriter(),
        );
        addTearDown(engine.dispose);

        final seenNodes = <GerakNode>[];
        var payload = 'v1';
        late StateSetter set;

        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (context, setState) {
                set = setState;
                return GerakPresence<({String id, String text})>(
                  engine: engine,
                  items: [(id: 'a', text: payload)],
                  itemKey: (item) => item.id,
                  layout: (children) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: children,
                  ),
                  builder: (_, item, node) {
                    seenNodes.add(node);
                    return _itemTile(id: item.id, label: item.text);
                  },
                );
              },
            ),
          ),
        );

        expect(find.text('v1'), findsOneWidget);
        set(() => payload = 'v2');
        await tester.pump();

        expect(find.text('v2'), findsOneWidget);
        expect(seenNodes.length, equals(2));
        expect(identical(seenNodes.first, seenNodes.last), isTrue);
      },
    );
  });

  group(SliverGerakPresence, () {
    testWidgets(
      'lazily builds only visible items and materializes offscreen items on scroll',
      (tester) async {
        final clock = ManualClock();
        final engine = createEngine<Object?>(
          clock: clock,
          writer: WidgetWriter(),
        );
        addTearDown(engine.dispose);

        final builtIds = <String>{};
        final items = List<String>.generate(40, (i) => 'row-$i');
        final controller = ScrollController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          _host(
            _SliverPresenceHarness(
              engine: engine,
              initialItems: items,
              viewportHeight: 160,
              controller: controller,
              builder: (_, id, _) {
                builtIds.add(id);
                return _itemTile(id: id, height: 40);
              },
            ),
          ),
        );

        expect(builtIds, contains('row-0'));
        expect(builtIds.length, lessThan(10));
        expect(builtIds, isNot(contains('row-30')));

        controller.jumpTo(30 * 40.0);
        await tester.pump();

        expect(builtIds, contains('row-30'));
      },
    );

    testWidgets(
      'animates add and remove, gates semantics and taps during exit, cleans up node, and glides siblings',
      (tester) async {
        final semantics = tester.ensureSemantics();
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

        try {
          Future<void> frame() async {
            elapsed += 16;
            await tester.pump(const Duration(milliseconds: 16));
          }

          final key = GlobalKey<_SliverPresenceHarnessState>();
          final nodes = <String, GerakNode>{};
          final enterCues = <PresenceCue>[];
          final taps = <String, int>{};

          await tester.pumpWidget(
            _host(
              _SliverPresenceHarness(
                key: key,
                engine: engine,
                initialItems: const ['a', 'b', 'c'],
                staggerMs: 30,
                enter: (el, cue) {
                  enterCues.add(cue);
                  el.run(
                    easeTo,
                    const EaseToParams(to: {'y': 0, 'opacity': 1}, ms: 200),
                  );
                },
                exit: (el, _) => el.removeWith(
                  easeTo,
                  const EaseToParams(to: {'opacity': 0}, ms: 200),
                ),
                builder: (_, id, node) {
                  nodes[id] = node;
                  return _itemTile(
                    id: id,
                    height: 40,
                    onTap: () => taps[id] = (taps[id] ?? 0) + 1,
                  );
                },
              ),
            ),
          );
          await frame();

          expect(find.semantics.byLabel('Item a'), findsOne);

          // Add 'd'.
          key.currentState!.setItems(const ['a', 'b', 'c', 'd']);
          await frame();
          expect(
            enterCues,
            equals([const PresenceCue(index: 3, stagger: 0, calm: false)]),
          );
          expect(nodes['d']!.opacity, lessThan(0.5));

          for (var i = 0; i < 20; i += 1) {
            await frame();
          }
          expect(nodes['d']!.opacity, closeTo(1, 1e-6));

          // Remove 'a': stays mounted during exit with ExcludeSemantics & IgnorePointer.
          key.currentState!.setItems(const ['b', 'c', 'd']);
          await frame();
          await frame();

          final nodeA = nodes['a']!;
          expect(nodeA.state, equals(NodeState.leaving));
          expect(find.byKey(const ValueKey<String>('tile-a')), findsOneWidget);
          expect(find.semantics.byLabel('Item a'), findsNothing);
          await tester.tapAt(const Offset(100, 20));
          expect(taps['a'] ?? 0, equals(0));

          // Wait until 'a' finishes exiting and is removed, triggering sibling relayout.
          for (var i = 0; i < 60; i += 1) {
            await frame();
          }

          expect(find.byKey(const ValueKey<String>('tile-a')), findsNothing);
          expect(() => nodeA.addListener(() {}), throwsFlutterError);
          expect(
            (tester.getCenter(find.byKey(const ValueKey<String>('tile-b'))) -
                    const Offset(100, 20))
                .distance,
            lessThan(0.5),
          );
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      're-entering mid-exit and GerakStageScope defaults work cleanly',
      (tester) async {
        final clock = ManualClock();
        final stage = GerakStage(clock: clock, policy: MotionPolicy.reduced);
        addTearDown(stage.dispose);

        final key = GlobalKey<_SliverPresenceHarnessState>();
        final cues = <PresenceCue>[];
        final nodes = <String, List<GerakNode>>{};

        await tester.pumpWidget(
          _host(
            GerakStageScope(
              stage: stage,
              child: _SliverPresenceHarness(
                key: key,
                initialItems: const ['a', 'b'],
                enter: (el, cue) {
                  cues.add(cue);
                  el.run(
                    easeTo,
                    EaseToParams(
                      to: const {'y': 0, 'opacity': 1},
                      ms: cue.calm ? 1 : 200,
                    ),
                  );
                },
                exit: (el, _) => el.removeWith(
                  easeTo,
                  const EaseToParams(to: {'opacity': 0}, ms: 300),
                ),
                builder: (_, id, node) {
                  (nodes[id] ??= []).add(node);
                  return _itemTile(id: id, height: 40);
                },
              ),
            ),
          ),
        );

        final firstB = nodes['b']!.last;
        key.currentState!.setItems(const ['a']);
        await tester.pump();
        clock.step(120);
        await tester.pump();

        // Re-add 'b' mid-exit.
        key.currentState!.setItems(const ['a', 'b']);
        await tester.pump();
        clock.step(50);
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(cues.last.calm, isTrue);
        expect(() => firstB.addListener(() {}), throwsFlutterError);
        expect(nodes['b']!.last.opacity, closeTo(1, 1e-6));
      },
    );

    testWidgets('disposes cleanly mid-exit without write or setState errors', (
      tester,
    ) async {
      final clock = ManualClock();
      final engine = createEngine<Object?>(
        clock: clock,
        writer: WidgetWriter(),
      );
      addTearDown(engine.dispose);

      final key = GlobalKey<_SliverPresenceHarnessState>();
      final nodes = <String, GerakNode>{};

      await tester.pumpWidget(
        _host(
          _SliverPresenceHarness(
            key: key,
            engine: engine,
            initialItems: const ['a', 'b'],
            exit: (el, _) => el.removeWith(
              easeTo,
              const EaseToParams(to: {'opacity': 0}, ms: 400),
            ),
            builder: (_, id, node) {
              nodes[id] = node;
              return _itemTile(id: id, height: 40);
            },
          ),
        ),
      );

      key.currentState!.setItems(const ['b']);
      await tester.pump();
      clock.step(60);
      await tester.pump();

      await tester.pumpWidget(const SizedBox.shrink());
      clock.step(100);
      await tester.pump();
      clock.step(400);
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(() => nodes['a']!.addListener(() {}), throwsFlutterError);
      expect(() => nodes['b']!.addListener(() {}), throwsFlutterError);
    });

    testWidgets(
      'omitting engine outside GerakStageScope throws FlutterError cleanly',
      (tester) async {
        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 200,
              height: 200,
              child: CustomScrollView(
                slivers: [
                  SliverGerakPresence<String>(
                    items: const ['a'],
                    itemKey: (id) => id,
                    builder: (_, id, _) => _itemTile(id: id),
                  ),
                ],
              ),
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
      'selfFade: true on GerakPresence and SliverGerakPresence avoids OpacityLayer with AsPicture',
      (tester) async {
        final clock = ManualClock();
        final engine = createEngine(clock: clock, writer: WidgetWriter());
        addTearDown(engine.dispose);
        final listKey = GlobalKey<_PresenceHarnessState>();

        await tester.pumpWidget(
          _host(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GerakPresence<String>(
                  key: listKey,
                  engine: engine,
                  items: const ['a'],
                  itemKey: (id) => id,
                  animateInitial: true,
                  selfFade: true,
                  builder: (_, id, node) => AsPicture(
                    node: node,
                    child: _itemTile(id: id, height: 40),
                  ),
                  layout: (children) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: children,
                  ),
                ),
                SizedBox(
                  width: 200,
                  height: 120,
                  child: CustomScrollView(
                    slivers: [
                      SliverGerakPresence<String>(
                        engine: engine,
                        items: const ['s1'],
                        itemKey: (id) => id,
                        animateInitial: true,
                        selfFade: true,
                        builder: (_, id, node) => AsPicture(
                          node: node,
                          child: _itemTile(id: id, height: 40),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

        // Mid-enter: both items are fading in via AsPicture with zero OpacityLayers.
        clock.step(100);
        await tester.pump();
        expect(fractionalOpacityLayerCount(tester), 0);
      },
    );
  });
}
