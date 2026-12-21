import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import 'support/drawn.dart';

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(alignment: Alignment.topLeft, child: child),
);

Widget _tapTarget({required VoidCallback onTap, String label = 'Action'}) =>
    Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: const SizedBox(width: 48, height: 48),
      ),
    );

class _BuildCounter extends StatelessWidget {
  final VoidCallback onBuild;
  final VoidCallback onTap;

  const _BuildCounter({required this.onBuild, required this.onTap});

  @override
  Widget build(BuildContext context) {
    onBuild();
    return _tapTarget(onTap: onTap);
  }
}

void main() {
  group(NodeState, () {
    test('reports isShown and isInteractive exhaustively for all states', () {
      expect(NodeState.placed.isShown, isTrue);
      expect(NodeState.placed.isInteractive, isTrue);

      expect(NodeState.leaving.isShown, isTrue);
      expect(NodeState.leaving.isInteractive, isFalse);

      expect(NodeState.kept.isShown, isFalse);
      expect(NodeState.kept.isInteractive, isFalse);

      expect(NodeState.removed.isShown, isFalse);
      expect(NodeState.removed.isInteractive, isFalse);
    });
  });

  group('$Moved hiddenBelow and leaving gating', () {
    late ManualClock clock;
    late WidgetWriter writer;
    late Engine<GerakNode> engine;

    setUp(() {
      clock = ManualClock(0);
      writer = WidgetWriter();
      engine = createEngine(clock: clock, writer: writer);
    });

    tearDown(() {
      engine.dispose();
    });

    final modes =
        <
          (
            String name,
            Widget Function(GerakNode node, VoidCallback onTap, double below)
            build,
          )
        >[
          (
            'fast path',
            (node, onTap, below) => Moved(
              node: node,
              hiddenBelow: below,
              child: _tapTarget(onTap: onTap),
            ),
          ),
          (
            'selfFade fast path',
            (node, onTap, below) => Moved(
              node: node,
              selfFade: true,
              hiddenBelow: below,
              child: _tapTarget(onTap: onTap),
            ),
          ),
          (
            'fadeScope path',
            (node, onTap, below) => Moved(
              node: node,
              fadeScope: true,
              hiddenBelow: below,
              child: _tapTarget(onTap: onTap),
            ),
          ),
          (
            'builder path',
            (node, onTap, below) => Moved(
              node: node,
              hiddenBelow: below,
              builder: (context, pose, child) => child!,
              child: _tapTarget(onTap: onTap),
            ),
          ),
        ];

    for (final (modeName, buildMoved) in modes) {
      testWidgets(
        'suppresses pointer hit-testing below hiddenBelow and restores at threshold ($modeName)',
        (tester) async {
          final node = GerakNode(name: modeName);
          addTearDown(node.dispose);
          var taps = 0;

          await tester.pumpWidget(
            _host(buildMoved(node, () => taps += 1, 0.05)),
          );
          final el = engine.element(node, const {'opacity': 1});
          clock.step(16);
          await tester.pump();

          await tester.tapAt(const Offset(24, 24));
          expect(taps, 1);

          el.set(const {'opacity': 0.04});
          clock.step(16);
          await tester.pump();

          await tester.tapAt(const Offset(24, 24));
          expect(taps, 1, reason: 'opacity below default 0.05 suppresses taps');

          el.set(const {'opacity': 0.05});
          clock.step(16);
          await tester.pump();

          await tester.tapAt(const Offset(24, 24));
          expect(taps, 2, reason: 'opacity at hiddenBelow accepts taps');
        },
      );
    }

    testWidgets(
      'custom hiddenBelow: 0 allows faded taps and hiddenBelow: 0.5 suppresses at 0.4',
      (tester) async {
        final nodeA = GerakNode(name: 'zero');
        final nodeB = GerakNode(name: 'half');
        addTearDown(() {
          nodeA.dispose();
          nodeB.dispose();
        });
        var tapsA = 0;
        var tapsB = 0;

        await tester.pumpWidget(
          _host(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Moved(
                  node: nodeA,
                  hiddenBelow: 0,
                  child: _tapTarget(onTap: () => tapsA += 1, label: 'Zero'),
                ),
                Moved(
                  node: nodeB,
                  hiddenBelow: 0.5,
                  child: _tapTarget(onTap: () => tapsB += 1, label: 'Half'),
                ),
              ],
            ),
          ),
        );

        final elA = engine.element(nodeA, const {'opacity': 0});
        final elB = engine.element(nodeB, const {'opacity': 0.4});
        clock.step(16);
        await tester.pump();

        await tester.tapAt(const Offset(24, 24));
        expect(tapsA, 1, reason: 'hiddenBelow: 0 lets opacity 0 receive taps');

        await tester.tapAt(const Offset(72, 24));
        expect(tapsB, 0, reason: 'opacity 0.4 is below hiddenBelow: 0.5');

        elB.set(const {'opacity': 0.5});
        clock.step(16);
        await tester.pump();

        await tester.tapAt(const Offset(72, 24));
        expect(tapsB, 1, reason: 'opacity 0.5 meets hiddenBelow: 0.5');

        // Leaving still suppresses taps even when hiddenBelow is 0.
        elA.removeWith(easeTo, const EaseToParams(to: {'opacity': 0}, ms: 200));
        clock.step(16);
        await tester.pump();

        expect(nodeA.state, NodeState.leaving);
        await tester.tapAt(const Offset(24, 24));
        expect(tapsA, 1);
      },
    );

    testWidgets(
      'excludes semantics when faded below hiddenBelow and restores when visible again',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          final node = GerakNode(name: 'fade-semantics');
          addTearDown(node.dispose);

          await tester.pumpWidget(
            _host(
              Moved(
                node: node,
                child: _tapTarget(onTap: () {}, label: 'Save'),
              ),
            ),
          );
          final el = engine.element(node, const {'opacity': 1});
          clock.step(16);
          await tester.pump();

          expect(find.semantics.byLabel('Save'), findsOne);

          el.set(const {'opacity': 0.02});
          clock.step(16);
          await tester.pump();

          expect(find.semantics.byLabel('Save'), findsNothing);

          el.set(const {'opacity': 0.8});
          clock.step(16);
          await tester.pump();

          expect(find.semantics.byLabel('Save'), findsOne);
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'excludes semantics and taps immediately on removeWith while staying onstage and keeping leaving state across exit writes',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          final node = GerakNode(name: 'exiting');
          addTearDown(node.dispose);
          var taps = 0;

          await tester.pumpWidget(
            _host(
              Moved(
                node: node,
                child: _tapTarget(onTap: () => taps += 1, label: 'Dismiss'),
              ),
            ),
          );
          final el = engine.element(node, const {'x': 0, 'opacity': 1});
          clock.step(16);
          await tester.pump();

          expect(node.state, NodeState.placed);
          expect(find.semantics.byLabel('Dismiss'), findsOne);

          el.removeWith(
            easeTo,
            const EaseToParams(to: {'x': 40, 'opacity': 0.9}, ms: 300),
          );

          // First exit write: still opaque and onstage, but leaving suppresses semantics & taps.
          clock.step(50);
          await tester.pump();

          expect(node.state, NodeState.leaving);
          expect(movedOffstage(tester), isFalse);
          expect(node.opacity, greaterThan(0.5));
          expect(find.semantics.byLabel('Dismiss'), findsNothing);
          await tester.tapAt(const Offset(24, 24));
          expect(taps, 0);

          // Subsequent exit writes keep NodeState.leaving until removal completes.
          final writesBefore = node.writes;
          clock.step(100);
          await tester.pump();

          expect(node.writes, greaterThan(writesBefore));
          expect(node.state, NodeState.leaving);
          expect(movedOffstage(tester), isFalse);

          // After exit completes, node transitions to removed and goes offstage.
          clock.step(250);
          await tester.pump();

          expect(node.state, NodeState.removed);
          expect(movedOffstage(tester), isTrue);
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'detaching a leaving node with keep: true transitions to kept and goes offstage',
      (tester) async {
        final node = GerakNode(name: 'leaving-to-kept');
        addTearDown(node.dispose);

        await tester.pumpWidget(
          _host(
            Moved(node: node, child: const SizedBox(width: 48, height: 48)),
          ),
        );
        final el = engine.element(node, const {'x': 0, 'opacity': 1});
        clock.step(16);
        await tester.pump();

        el.removeWith(
          easeTo,
          const EaseToParams(to: {'x': 40, 'opacity': 0.9}, ms: 300),
        );
        clock.step(50);
        await tester.pump();

        expect(node.state, NodeState.leaving);
        expect(movedOffstage(tester), isFalse);

        writer.detach(node, keep: true);
        await tester.pump();

        expect(node.state, NodeState.kept);
        expect(movedOffstage(tester), isTrue);

        writer.write(node, const {'x': 0, 'opacity': 1});
        await tester.pump();

        expect(node.state, NodeState.placed);
        expect(movedOffstage(tester), isFalse);
      },
    );

    testWidgets(
      'fast path does not rebuild child widget when opacity crosses hiddenBelow',
      (tester) async {
        final node = GerakNode(name: 'no-rebuild');
        addTearDown(node.dispose);
        var builds = 0;
        var taps = 0;

        await tester.pumpWidget(
          _host(
            Moved(
              node: node,
              child: _BuildCounter(
                onBuild: () => builds += 1,
                onTap: () => taps += 1,
              ),
            ),
          ),
        );
        expect(builds, 1);

        final el = engine.element(node, const {'opacity': 1});
        clock.step(16);
        await tester.pump();
        expect(builds, 1);

        el.set(const {'opacity': 0.01});
        clock.step(16);
        await tester.pump();
        expect(builds, 1);
        await tester.tapAt(const Offset(24, 24));
        expect(taps, 0);

        el.set(const {'opacity': 0.9});
        clock.step(16);
        await tester.pump();
        expect(builds, 1);
        await tester.tapAt(const Offset(24, 24));
        expect(taps, 1);
      },
    );

    testWidgets(
      'place(node, drawn: true) unwraps cleanly through interaction gate',
      (tester) async {
        final fastNode = GerakNode(name: 'fast');
        final builderNode = GerakNode(name: 'builder');
        addTearDown(() {
          fastNode.dispose();
          builderNode.dispose();
        });

        await tester.pumpWidget(
          _host(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Moved(
                  node: fastNode,
                  alignment: Alignment.centerLeft,
                  child: const SizedBox(width: 100, height: 40),
                ),
                Moved(
                  node: builderNode,
                  alignment: Alignment.centerLeft,
                  builder: (context, pose, child) => child!,
                  child: const SizedBox(width: 100, height: 40),
                ),
              ],
            ),
          ),
        );

        engine.element(fastNode, const {'x': 12, 'scale': 0.5});
        engine.element(builderNode, const {'x': 20, 'scale': 0.5});
        clock.step(16);
        await tester.pump();

        expect(place(fastNode), const Offset(50, 20));
        expect(place(fastNode, drawn: true), const Offset(37, 20));
        expect(place(builderNode), const Offset(50, 60));
        expect(place(builderNode, drawn: true), const Offset(45, 60));
      },
    );
  });
}
