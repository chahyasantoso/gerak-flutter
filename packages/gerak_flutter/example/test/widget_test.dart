import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:jar/app.dart';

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
    expect(
      tester.widget<SwapText>(find.byKey(const ValueKey('status'))).text,
      'Sealed with 3 cookies',
    );
  });

  testWidgets(
    'the status line swaps letter by letter and draws nothing out of place',
    (tester) async {
      final report = await checkScene(
        tester,
        () => const JarApp(),
        SceneScript.parse('''
{"steps": [
  {"frame": "start"},
  {"tap": {"text": "Add"}}, {"wait": 900},
  {"tap": {"text": "Add"}}, {"wait": 900},
  {"tap": {"text": "Remove"}}, {"wait": 900},
  {"tap": {"text": "Seal"}}, {"wait": 1200},
  {"frame": "end"}
]}
'''),
        size: const Size(400, 700),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    },
  );
}
