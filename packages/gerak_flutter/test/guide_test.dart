// The Flutter examples in gerak's doc/guide.md, pumped as written, so the guide stays true.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

class _Crumb {}

void main() {
  testWidgets('nodes, text, scroll and writers from the guide', (tester) async {
    var elapsed = 0.0;
    final clock = FrameClock(now: () => elapsed);
    final widgets = WidgetWriter();
    final crumbs = CanvasWriter<_Crumb>(draw: (canvas, node, pose) {});
    final engine = createEngine<Object>(
      clock: clock,
      writer: routeWriters<GerakNode, _Crumb>(widgets, crumbs),
    );

    final box = GerakNode(name: 'box');
    engine.element(box, const {'x': 0, 'opacity': 1});
    engine.element(_Crumb(), const {'x': 0});

    final split = splitText(
      'Cookie jar',
      by: SplitTextBy.letters,
      name: 'letter',
    );
    for (final (i, piece) in split.pieces.indexed) {
      final letter = engine.element(piece.node, const {'y': -40, 'opacity': 0});
      letter.run(
        springTo,
        const SpringToParams(to: {'y': 0, 'opacity': 1}),
        at: engine.time().current + stagger(i, split.pieces.length, each: 40),
      );
    }

    final controller = ScrollController();
    final progress = scrollValue(engine, controller);
    final hero = GerakNode(name: 'hero');
    engine
        .element(hero, const {'y': 0})
        .run(
          scrub(easeTo, ms: 1),
          const EaseToParams(to: {'y': -120}, ms: 1),
          time: progress.value,
        );

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            Moved(node: box, child: const SizedBox(width: 20, height: 20)),
            Moved(
              node: box,
              builder: (context, pose, child) => Text('${pose['x']?.round()}'),
            ),
            SplitText(split, style: const TextStyle(fontSize: 34)),
            Moved(node: hero, child: const SizedBox(height: 10)),
            Expanded(
              child: ScrollValueRefresh(
                scroll: [progress],
                child: ListView(
                  controller: controller,
                  children: [
                    for (var i = 0; i < 40; i++)
                      SizedBox(height: 50, child: Text('$i')),
                  ],
                ),
              ),
            ),
            GerakCanvas(writer: crumbs),
          ],
        ),
      ),
    );
    for (var i = 0; i < 150; i++) {
      elapsed += 16;
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect([
      for (final n in split.nodes) n.pose,
    ], everyElement(containsPair('y', closeTo(0, 0.01))));

    controller.jumpTo(controller.position.maxScrollExtent);
    elapsed += 16;
    await tester.pump(const Duration(milliseconds: 16));
    expect(progress.value.current, 1);
    expect(hero.pose['y'], closeTo(-120, 0.01));

    progress.stop();
    clock.stop();
    widgets.dispose();
    for (final node in [box, hero, ...split.nodes]) {
      node.dispose();
    }
    controller.dispose();
  });

  testWidgets('the stage from the guide', (tester) async {
    final stage = GerakStage();
    addTearDown(stage.dispose);
    final box = stage.engine.element(stage.node('box'), const {'x': 0});
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: GerakStageScope(
          stage: stage,
          child: Moved(node: stage.node('box'), child: const SizedBox()),
        ),
      ),
    );

    box.springTo({'x': 60}, spring: SpringOptions.feel(ms: 300));
    await tester.pumpAndSettle();

    expect(stage.node('box').pose['x'], closeTo(60, 0.01));
  });
}
