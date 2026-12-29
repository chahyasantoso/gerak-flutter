import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import 'support/drawn.dart';

Widget host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(alignment: Alignment.topLeft, child: child),
);

Offset translationOf(WidgetTester tester) {
  final t = movedTransform(tester).getTranslation();
  return Offset(t.x, t.y);
}

void main() {
  testWidgets('a Moved widget shows each pose the engine writes', (
    tester,
  ) async {
    final clock = ManualClock(0);
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    final node = GerakNode(name: 'box');
    await tester.pumpWidget(
      host(Moved(node: node, child: const SizedBox(width: 20, height: 20))),
    );
    final el = engine.element(node, const {'x': 0, 'opacity': 1});
    el.run(easeTo, const EaseToParams(to: {'x': 100, 'opacity': 0.5}, ms: 200));
    clock.to(100);
    await tester.pump();
    final mid = translationOf(tester).dx;
    expect(mid, greaterThan(10));
    expect(mid, lessThan(90));
    clock.to(250);
    await tester.pump();
    expect(translationOf(tester).dx, closeTo(100, 1e-9));
    expect(movedOpacity(tester), 0.5);
  });

  testWidgets('a node draws its rest pose until the engine first writes it', (
    tester,
  ) async {
    final clock = ManualClock(0);
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    final node = GerakNode(name: 'veil', rest: const {'opacity': 0, 'y': 12});
    await tester.pumpWidget(
      host(Moved(node: node, child: const SizedBox(width: 20, height: 20))),
    );
    expect(node.writes, 0);
    expect(movedOpacity(tester), 0);
    expect(translationOf(tester), const Offset(0, 12));
    engine.element(node, const {'opacity': 1});
    await tester.pump();
    expect(node.writes, greaterThan(0));
    expect(movedOpacity(tester), 1);
    expect(translationOf(tester), Offset.zero, reason: 'the write replaces it');
  });

  testWidgets(
    'a tap lands where the node is drawn, not where it was laid out',
    (tester) async {
      final clock = ManualClock(0);
      final engine = createEngine(clock: clock, writer: WidgetWriter());
      final node = GerakNode();
      var taps = 0;
      await tester.pumpWidget(
        host(
          Moved(
            node: node,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps += 1,
              child: const SizedBox(width: 20, height: 20),
            ),
          ),
        ),
      );
      engine.element(node, const {'x': 200, 'y': 0});
      clock.to(16);
      await tester.pump();
      await tester.tapAt(const Offset(10, 10));
      expect(taps, 0);
      await tester.tapAt(const Offset(210, 10));
      expect(taps, 1);
    },
  );

  testWidgets('a removed node goes offstage after its exit and tells the app', (
    tester,
  ) async {
    final clock = ManualClock(0);
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    final removed = <GerakNode>[];
    final node = GerakNode(onRemoved: removed.add);
    await tester.pumpWidget(
      host(Moved(node: node, child: const SizedBox(width: 20, height: 20))),
    );
    final el = engine.element(node, const {'x': 0, 'y': 0, 'opacity': 1});
    clock.to(16);
    el.removeWith(throwOut, const ThrowOutParams(vx: 100, vy: -100, ms: 300));
    clock.to(200);
    await tester.pump();
    expect(node.state, NodeState.leaving);
    expect(movedOffstage(tester), isFalse);
    expect(removed, isEmpty);
    clock.to(400);
    await tester.pump();
    expect(node.state, NodeState.removed);
    expect(removed, [node]);
    expect(movedOffstage(tester), isTrue);
  });

  testWidgets('custom keys reach the builder', (tester) async {
    final clock = ManualClock(0);
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    final node = GerakNode();
    await tester.pumpWidget(
      host(
        Moved(
          node: node,
          builder: (context, pose, child) =>
              Text('hue ${(pose['hue'] ?? 0).round()}'),
        ),
      ),
    );
    final el = engine.element(node, const {'hue': 0});
    el.run(easeTo, const EaseToParams(to: {'hue': 120}, ms: 100));
    clock.to(200);
    await tester.pump();
    expect(find.text('hue 120'), findsOneWidget);
    expect(
      tester.widget<Transform>(find.byType(Transform)).transform.isIdentity(),
      isTrue,
    );
  });

  test('a write after dispose throws', () {
    final writer = WidgetWriter()..dispose();
    expect(
      () => writer.write(GerakNode(), const {'x': 1}),
      throwsA(isA<StateError>()),
    );
  });

  testWidgets(
    'a page that closes mid-motion is safe without stopping its clock',
    (tester) async {
      final clock = FrameClock();
      final engine = createEngine(clock: clock, writer: WidgetWriter());
      final node = GerakNode();
      await tester.pumpWidget(
        host(Moved(node: node, child: const SizedBox(width: 20, height: 20))),
      );
      engine
          .element(node, const {'x': 0})
          .run(easeTo, const EaseToParams(to: {'x': 100}, ms: 400));
      await tester.pump(const Duration(milliseconds: 16));

      await tester.pumpWidget(const SizedBox());
      engine.dispose();
      node.dispose();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      expect(engine.disposed, isTrue);
      clock.stop();
    },
  );

  testWidgets('selfFade skips Opacity layer while keeping node.opacity', (
    tester,
  ) async {
    final clock = ManualClock(0);
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    final node = GerakNode();
    await tester.pumpWidget(
      host(
        Moved(
          node: node,
          selfFade: true,
          builder: (context, pose, _) =>
              Text('op ${node.opacity.toStringAsFixed(1)}'),
        ),
      ),
    );
    engine
        .element(node, const {'opacity': 1})
        .run(easeTo, const EaseToParams(to: {'opacity': 0.5}, ms: 100));
    clock.to(200);
    await tester.pump();
    expect(node.opacity, closeTo(0.5, 1e-6));
    expect(find.text('op 0.5'), findsOneWidget);
    expect(find.byType(Opacity), findsNothing);
  });

  testWidgets(
    'fadeScope fades through FadeScope with no layer between 0 and 1, and keeps the child',
    (tester) async {
      final clock = ManualClock(0);
      final engine = createEngine(clock: clock, writer: WidgetWriter());
      final node = GerakNode();
      var mounts = 0;
      await tester.pumpWidget(
        host(
          FadeScope(
            opacity: 0.5,
            child: Moved(
              node: node,
              fadeScope: true,
              child: Builder(
                builder: (context) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('scope ${FadeScope.of(context)}'),
                    _MountCounter(onMount: () => mounts++),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final el = engine.element(node, const {'opacity': 1});
      el.set(const {'opacity': 0.5});
      clock.to(16);
      await tester.pump();
      expect(find.text('scope 0.25'), findsOneWidget);
      final partial = tester
          .widgetList<Opacity>(find.byType(Opacity))
          .where((o) => o.opacity > 0 && o.opacity < 1);
      expect(partial, isEmpty);

      el.set(const {'opacity': 0});
      clock.to(32);
      await tester.pump();
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 0);
      el.set(const {'opacity': 1});
      clock.to(48);
      await tester.pump();
      expect(find.text('scope 0.5'), findsOneWidget);
      expect(mounts, 1);
    },
  );

  test('fadeTextStyle fades the colour and the shadows, and leaves a full fade alone', () {
    const style = TextStyle(
      color: Color(0xFF102030),
      shadows: [Shadow(color: Color(0x80000000), blurRadius: 4)],
    );
    expect(identical(fadeTextStyle(style, 1), style), isTrue);
    final half = fadeTextStyle(style, 0.5);
    expect(half.color!.a, closeTo(0.5, 1e-3));
    expect(half.shadows!.single.color.a, closeTo(0.25, 1e-2));
    expect(half.shadows!.single.blurRadius, 4);
  });

  testWidgets('Moved keeps child state when transform or opacity keys appear', (
    tester,
  ) async {
    final clock = ManualClock(0);
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    final node = GerakNode();
    var mounts = 0;
    await tester.pumpWidget(
      host(
        Moved(
          node: node,
          child: _MountCounter(onMount: () => mounts++),
        ),
      ),
    );
    expect(mounts, 1);
    final el = engine.element(node, const {});
    await tester.pump();
    el.set(const {'x': 12, 'opacity': 0.5});
    clock.to(16);
    await tester.pump();
    expect(mounts, 1);
  });

  testWidgets(
    'Moved(repaintBoundary: true) isolates both parent and child, keeps hit-testing and place(drawn: true)',
    (tester) async {
      final clock = ManualClock(0);
      final engine = createEngine(clock: clock, writer: WidgetWriter());
      final node = GerakNode(name: 'box');
      final parentKey = GlobalKey();
      var childPaints = 0;
      var parentPaints = 0;
      var taps = 0;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: parentKey,
            child: SizedBox.expand(
              child: CustomPaint(
                painter: _PaintCounter(() => parentPaints += 1),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Moved(
                    node: node,
                    repaintBoundary: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => taps += 1,
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CustomPaint(
                          painter: _PaintCounter(() => childPaints += 1),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(parentPaints, 1);
      expect(childPaints, 1);

      final el = engine.element(node, const {'x': 0, 'y': 0});
      el.run(easeTo, const EaseToParams(to: {'x': 160, 'y': 40}, ms: 160));
      for (var t = 16.0; t <= 160.0; t += 16.0) {
        clock.to(t);
        await tester.pump();
      }

      expect(
        parentPaints,
        1,
        reason: 'moving Moved(repaintBoundary: true) must not repaint parent',
      );
      expect(
        childPaints,
        1,
        reason: 'moving Moved(repaintBoundary: true) must not repaint child',
      );
      expect(place(node), const Offset(12, 12));
      expect(place(node, drawn: true)!.dx, closeTo(172, 1e-3));
      expect(place(node, drawn: true)!.dy, closeTo(52, 1e-3));

      // Tap lands where the node is drawn, outside its laid-out 24x24 box.
      await tester.tapAt(const Offset(12, 12));
      expect(taps, 0);
      await tester.tapAt(const Offset(172, 52));
      expect(taps, 1);
    },
  );
}

class _PaintCounter extends CustomPainter {
  final VoidCallback onPaint;
  _PaintCounter(this.onPaint);

  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(_PaintCounter old) => false;
}

class _MountCounter extends StatefulWidget {
  final VoidCallback onMount;
  const _MountCounter({required this.onMount});

  @override
  State<_MountCounter> createState() => _MountCounterState();
}

class _MountCounterState extends State<_MountCounter> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
