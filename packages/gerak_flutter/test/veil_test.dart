import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

void main() {
  testWidgets('PageVeil draws its colour over the page, by the pose', (
    tester,
  ) async {
    final stage = GerakStage(clock: ManualClock());
    addTearDown(stage.dispose);
    final node = GerakNode(name: 'page');
    final element = stage.engine.element(node, const {'veil': 0});
    var taps = 0;
    final page = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PageVeil(
          node: node,
          color: const Color(0xFF204060),
          child: GestureDetector(
            key: page,
            behavior: HitTestBehavior.opaque,
            onTap: () => taps += 1,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    RenderObject veil() => tester.renderObject(
      find.descendant(
        of: find.byType(PageVeil),
        matching: find.byType(CustomPaint),
      ),
    );
    expect(veil(), paintsNothing);

    element.set(const {'veil': 0.5});
    stage.engine.draw();
    await tester.pump();
    expect(
      veil(),
      paints..rect(color: const Color(0xFF204060).withValues(alpha: 0.5)),
    );
    await tester.tapAt(const Offset(100, 100));
    expect(taps, 1, reason: 'the page takes touches through its veil');
  });

  testWidgets('firstLook has Flutter draw a page that does not show yet', (
    tester,
  ) async {
    final stage = GerakStage(clock: ManualClock());
    addTearDown(stage.dispose);
    final node = GerakNode(name: 'page');
    final element = stage.engine.element(node, {'opacity': firstLook(0, 0)});
    var drawn = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PageVeil(
          node: node,
          color: const Color(0xFF204060),
          child: CustomPaint(painter: _Count(() => drawn += 1)),
        ),
      ),
    );
    expect(drawn, 1);
    element.set({'opacity': firstLook(0.3, 0)});
    stage.engine.draw();
    await tester.pump();
    element.set({'opacity': firstLook(0.6, 1)});
    stage.engine.draw();
    await tester.pump();
    expect(drawn, 1, reason: 'it has its drawing already as it shows');
  });

  testWidgets(
    'Scrim fades without OpacityLayer, rebuilds, or parent repaints, and quantises alpha',
    (tester) async {
      final stage = GerakStage(clock: ManualClock());
      addTearDown(stage.dispose);
      final node = GerakNode(name: 'scrim');
      final element = stage.engine.element(node, const {'opacity': 0});
      final parentKey = GlobalKey();
      var builds = 0;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: parentKey,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: ColoredBox(color: Color(0xFFFFFFFF)),
                ),
                Positioned.fill(
                  child: Builder(
                    builder: (_) {
                      builds += 1;
                      return Scrim(node: node, color: const Color(0x80204060));
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      expect(builds, 1);

      final parentTracker = RepaintTracker.of(
        tester.renderObject(find.byKey(parentKey)),
      );
      final scrimTracker = RepaintTracker.of(
        tester.renderObject(find.byType(Scrim)),
      );

      element.set(const {'opacity': 0.5});
      stage.engine.draw();
      await tester.pump();
      expect(builds, 1, reason: 'fading a Scrim never rebuilds');
      expect(fractionalOpacityLayerCount(tester), 0);
      expect(parentTracker.sample(), isFalse);
      expect(scrimTracker.sample(), isTrue);

      // Sub-1/255 tail and non-opacity keys must not trigger extra scrim repaints.
      element.set(const {'opacity': 0.5001, 'rotation': 0.2});
      stage.engine.draw();
      await tester.pump();
      expect(scrimTracker.sample(), isFalse);
      expect(parentTracker.sample(), isFalse);
    },
  );

  testWidgets(
    'Scrim gates onTap, absorbPointers, and passive hits on hiddenBelow',
    (tester) async {
      final stage = GerakStage(clock: ManualClock());
      addTearDown(stage.dispose);
      final node = GerakNode(name: 'scrim');
      final element = stage.engine.element(node, const {'opacity': 1});
      var belowTaps = 0;
      var scrimTaps = 0;

      Widget buildStack({VoidCallback? onTap, bool absorbPointers = false}) =>
          Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => belowTaps += 1,
                    child: const SizedBox.expand(),
                  ),
                ),
                Positioned.fill(
                  child: Scrim(
                    node: node,
                    color: const Color(0x80000000),
                    onTap: onTap,
                    absorbPointers: absorbPointers,
                  ),
                ),
              ],
            ),
          );

      // Interactive onTap scrim: intercepts while visible, lets taps pass below hiddenBelow.
      await tester.pumpWidget(buildStack(onTap: () => scrimTaps += 1));
      await tester.tapAt(const Offset(50, 50));
      expect(scrimTaps, 1);
      expect(belowTaps, 0);

      element.set(const {'opacity': 0.01});
      stage.engine.draw();
      await tester.pump();
      await tester.tapAt(const Offset(50, 50));
      expect(scrimTaps, 1);
      expect(belowTaps, 1);

      // absorbPointers scrim: blocks while visible, lets taps pass below hiddenBelow.
      element.set(const {'opacity': 1});
      stage.engine.draw();
      await tester.pumpWidget(buildStack(absorbPointers: true));
      await tester.tapAt(const Offset(50, 50));
      expect(belowTaps, 1);

      element.set(const {'opacity': 0});
      stage.engine.draw();
      await tester.pump();
      await tester.tapAt(const Offset(50, 50));
      expect(belowTaps, 2);

      // Passive scrim (no onTap, absorbPointers: false): always lets taps pass through.
      element.set(const {'opacity': 1});
      stage.engine.draw();
      await tester.pumpWidget(buildStack());
      await tester.tapAt(const Offset(50, 50));
      expect(belowTaps, 3);
    },
  );
}

class _Count extends CustomPainter {
  final VoidCallback onPaint;

  _Count(this.onPaint);

  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(_Count old) => false;
}
