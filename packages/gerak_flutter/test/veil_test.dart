import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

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
}
