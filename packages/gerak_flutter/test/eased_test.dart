import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

Widget _host(
  Engine<GerakNode> engine, {
  required bool open,
  bool reduced = false,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Eased(
    engine: engine,
    opacity: open ? 1 : 0,
    offset: open ? Offset.zero : const Offset(0, 40),
    ms: 200,
    reduced: reduced,
    child: const SizedBox(width: 20, height: 20),
  ),
);

double _opacity(WidgetTester tester) =>
    tester.widget<Opacity>(find.byType(Opacity)).opacity;

void main() {
  testWidgets(
    'Eased shows its first value at once, then eases to each new one',
    (tester) async {
      final clock = ManualClock(0);
      final engine = createEngine(clock: clock, writer: WidgetWriter());
      addTearDown(engine.dispose);
      await tester.pumpWidget(_host(engine, open: false));
      clock.step(16);
      await tester.pump();
      expect(_opacity(tester), 0);

      await tester.pumpWidget(_host(engine, open: true));
      clock.step(100);
      await tester.pump();
      final mid = _opacity(tester);
      expect(mid, greaterThan(0.1));
      expect(mid, lessThan(0.9));

      clock.step(150);
      await tester.pump();
      expect(_opacity(tester), closeTo(1, 1e-9));
    },
  );

  testWidgets('Eased with reduced jumps to the new value', (tester) async {
    final clock = ManualClock(0);
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    addTearDown(engine.dispose);
    await tester.pumpWidget(_host(engine, open: true, reduced: true));
    await tester.pumpWidget(_host(engine, open: false, reduced: true));
    clock.step(16);
    await tester.pump();
    expect(_opacity(tester), 0);
  });
}
