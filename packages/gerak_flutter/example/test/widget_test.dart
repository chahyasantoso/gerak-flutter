import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:jar/main.dart';

void main() {
  testWidgets('adds cookies, throws one out and seals the lid', (tester) async {
    // The engine reads the test's own frame time, so pumps move the motion.
    final clock = FrameClock(
      now: () =>
          tester.binding.currentSystemFrameTimeStamp.inMicroseconds / 1000,
    );
    await tester.pumpWidget(JarApp(clock: clock));
    Iterable<GerakNode> cookies() => tester
        .widgetList<Moved>(find.byType(Moved))
        .map((moved) => moved.node)
        .where((node) => node.name.startsWith('cookie'));

    for (var i = 0; i < 4; i += 1) {
      await tester.tap(find.text('Add'));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(cookies(), hasLength(4));
    expect(cookies().first.pose['y'], closeTo(0, 0.5));

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(cookies(), hasLength(3));

    await tester.tap(find.text('Seal'));
    await tester.pumpAndSettle();
    final lid = tester
        .widgetList<Moved>(find.byType(Moved))
        .firstWhere((moved) => moved.node.name == 'lid')
        .node;
    expect(lid.pose['rotate'], closeTo(0, 0.5));
  });
}
