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
  Widget count(
    Engine<GerakNode> engine,
    String text, {
    int minDigits = 0,
    bool pad = false,
    TextStyle style = const TextStyle(fontSize: 20),
  }) => Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: RollingCount(
        text,
        engine: engine,
        style: style,
        minDigits: minDigits,
        pad: pad,
      ),
    ),
  );

  testWidgets('minDigits keeps room, the number at its end', (tester) async {
    final engine = createEngine(clock: ManualClock(0), writer: WidgetWriter());
    addTearDown(engine.dispose);
    await tester.pumpWidget(count(engine, '9'));
    final one = tester.getSize(find.byType(RollingCount)).width;
    await tester.pumpWidget(count(engine, '9', minDigits: 3));
    final kept = tester.getSize(find.byType(RollingCount));
    expect(kept.width, closeTo(one * 3, 0.01));
    await tester.pumpWidget(count(engine, '10', minDigits: 3));
    expect(tester.getSize(find.byType(RollingCount)), kept);
    final nine = tester.getRect(find.text('0').first);
    expect(nine.right, closeTo(kept.width, 0.5), reason: 'at the end');
    await tester.pumpWidget(count(engine, '1234', minDigits: 3));
    expect(
      tester.getSize(find.byType(RollingCount)).width,
      closeTo(one * 4, 0.01),
      reason: 'more digits take more room',
    );
  });

  testWidgets('pad fills minDigits with leading zeros', (tester) async {
    final engine = createEngine(clock: ManualClock(0), writer: WidgetWriter());
    addTearDown(engine.dispose);
    await tester.pumpWidget(count(engine, '7', minDigits: 2, pad: true));
    expect(
      tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).join(),
      '07',
    );
    expect(
      tester.getSemantics(find.byType(RollingCount)).label,
      '7',
      reason: 'read as the number',
    );
  });

  testWidgets('a new style draws the number afresh, not rolling', (
    tester,
  ) async {
    final clock = ManualClock(0);
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    addTearDown(engine.dispose);
    await tester.pumpWidget(count(engine, '12'));
    clock.step(16);
    await tester.pump();
    await tester.pumpWidget(
      count(engine, '13', style: const TextStyle(fontSize: 30)),
    );
    clock.step(16);
    await tester.pump();
    for (final moved in tester.widgetList<Moved>(find.byType(Moved))) {
      expect(moved.node.pose['y'] ?? 0, 0, reason: moved.node.name);
      expect(moved.node.opacity, 1, reason: moved.node.name);
    }
    expect(
      tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).join(),
      '13',
    );
  });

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

  testWidgets('switching reduced on mid-roll stops it on the next frame', (
    tester,
  ) async {
    final clock = ManualClock(0);
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    addTearDown(engine.dispose);

    await tester.pumpWidget(_host(engine, '11'));
    clock.step(16);
    await tester.pump();

    await tester.pumpWidget(_host(engine, '18'));
    clock.step(100);
    await tester.pump();
    expect(
      tester
          .widgetList<Moved>(find.byType(Moved))
          .any((m) => (m.node.pose['y'] ?? 0).abs() > 2),
      isTrue,
      reason: 'midway through its roll',
    );

    await tester.pumpWidget(_host(engine, '18', reduced: true));
    clock.step(16);
    await tester.pump();
    expect(_shown(tester), '18');
    expect(clock.pending(), isFalse);
  });

  testWidgets(
    'switching reduced on mid-roll while the digit changes shows the new digit at rest',
    (tester) async {
      final clock = ManualClock(0);
      final engine = createEngine(clock: clock, writer: WidgetWriter());
      addTearDown(engine.dispose);

      await tester.pumpWidget(_host(engine, '11'));
      clock.step(16);
      await tester.pump();

      await tester.pumpWidget(_host(engine, '18'));
      clock.step(100);
      await tester.pump();

      await tester.pumpWidget(_host(engine, '19', reduced: true));
      clock.step(16);
      await tester.pump();
      expect(_shown(tester), '19');
      expect(clock.pending(), isFalse);
    },
  );

  testWidgets('switching reduced on leaves a count that never rolled alone', (
    tester,
  ) async {
    final clock = ManualClock(0);
    final collector = CollectingWriter<GerakNode>(clock);
    final engine = createEngine(
      clock: clock,
      writer: composeWriters([WidgetWriter(), collector]),
    );
    addTearDown(engine.dispose);

    await tester.pumpWidget(_host(engine, '42'));
    final movedBefore = tester.widgetList<Moved>(find.byType(Moved)).length;
    final cutsBefore = collector.cuts.length;

    await tester.pumpWidget(_host(engine, '42', reduced: true));
    clock.step(16);
    await tester.pump();
    expect(_shown(tester), '42');
    expect(tester.widgetList<Moved>(find.byType(Moved)).length, movedBefore);
    expect(collector.cuts.length, cutsBefore);
    expect(clock.pending(), isFalse);
  });
}
