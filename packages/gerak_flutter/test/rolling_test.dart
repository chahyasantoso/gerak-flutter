import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

Widget _host(Engine<GerakNode> engine, String text, {bool reduced = false}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RollingCount(
          text,
          engine: engine,
          reduced: reduced,
          style: const TextStyle(fontSize: 20),
        ),
      ),
    );

/// The characters that can be seen this frame, left to right.
String _shown(WidgetTester tester) {
  final shown = StringBuffer();
  for (final moved in tester.widgetList<Moved>(find.byType(Moved))) {
    final pose = moved.node.pose;
    if ((pose['opacity'] ?? 1) <= 0.01 || (pose['y'] ?? 0).abs() > 2) continue;
    shown.write(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byWidget(moved),
              matching: find.byType(Text),
            ),
          )
          .data,
    );
  }
  return '$shown';
}

void main() {
  testWidgets('RollingCount names its digit nodes after its name', (
    tester,
  ) async {
    final engine = createEngine(clock: ManualClock(0), writer: WidgetWriter());
    addTearDown(engine.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RollingCount('12', engine: engine, name: 'track 3 reps'),
      ),
    );
    expect(
      {
        for (final m in tester.widgetList<Moved>(find.byType(Moved)))
          m.node.name,
      },
      {'track 3 reps roll in'},
    );
  });

  testWidgets('RollingCount rolls a changed digit and keeps its width', (
    tester,
  ) async {
    final clock = ManualClock(0);
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    addTearDown(engine.dispose);
    await tester.pumpWidget(_host(engine, r'$11'));
    clock.step(16);
    await tester.pump();
    expect(_shown(tester), r'$11');
    final width = tester.getSize(find.byType(RollingCount)).width;

    await tester.pumpWidget(_host(engine, r'$18'));
    clock.step(100);
    await tester.pump();
    expect(
      tester
          .widgetList<Moved>(find.byType(Moved))
          .any((m) => (m.node.pose['y'] ?? 0).abs() > 2),
      isTrue,
      reason: 'a digit is midway through its roll',
    );
    expect(tester.getSize(find.byType(RollingCount)).width, width);

    clock.step(400);
    await tester.pump();
    expect(_shown(tester), r'$18');
  });

  testWidgets(
    'RollingCount grows a digit that rolls in, or swaps at once when reduced',
    (tester) async {
      final clock = ManualClock(0);
      final engine = createEngine(clock: clock, writer: WidgetWriter());
      addTearDown(engine.dispose);
      await tester.pumpWidget(_host(engine, '9'));
      await tester.pumpWidget(_host(engine, '10'));
      clock.step(600);
      await tester.pump();
      expect(_shown(tester), '10');

      await tester.pumpWidget(_host(engine, '42', reduced: true));
      clock.step(16);
      await tester.pump();
      expect(_shown(tester), '42');
    },
  );
}
