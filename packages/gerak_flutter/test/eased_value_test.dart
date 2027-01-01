import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);
const _green = Color(0xFF00FF00);

/// The colour the box under test is drawn in.
Color _shown(WidgetTester tester) =>
    tester.widget<ColoredBox>(find.byKey(const ValueKey('box'))).color;

Widget _box(Engine<Object?> engine, Color colour, {bool reduced = false}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: EasedValue.color(
        engine: engine,
        value: colour,
        ms: 200,
        reduced: reduced,
        builder: (context, colour, child) =>
            ColoredBox(key: const ValueKey('box'), color: colour, child: child),
        child: const SizedBox.square(dimension: 20),
      ),
    );

/// A play button whose face swaps on each tap.
class _Button extends StatefulWidget {
  const _Button();

  @override
  State<_Button> createState() => _ButtonState();
}

class _ButtonState extends State<_Button> {
  late final engine = createEngine<Object>(
    clock: FrameClock(),
    writer: WidgetWriter(),
  );
  var _playing = false;

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: GestureDetector(
        key: const ValueKey('play'),
        onTap: () => setState(() => _playing = !_playing),
        child: EasedValue.color(
          engine: engine,
          value: _playing ? _blue : _red,
          builder: (context, colour, child) => ColoredBox(
            color: colour,
            child: SizedBox.square(dimension: 64, child: child),
          ),
          child: GerakSwitcher(
            engine: engine,
            child: Text(_playing ? 'Done' : 'Play', key: ValueKey(_playing)),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'EasedValue shows its first value at once, then blends to each new one',
    (tester) async {
      final clock = ManualClock(0);
      final engine = createEngine(clock: clock, writer: WidgetWriter());
      addTearDown(engine.dispose);
      await tester.pumpWidget(_box(engine, _red));
      expect(_shown(tester), _red);

      await tester.pumpWidget(_box(engine, _blue));
      // Until the engine draws its next frame, the change shows from where it starts.
      expect(_shown(tester), _red);
      clock.step(100);
      await tester.pump();
      final mid = _shown(tester);
      expect(mid.r, greaterThan(0.1));
      expect(mid.b, greaterThan(0.1));

      // A change midway carries on from what shows, without a step.
      await tester.pumpWidget(_box(engine, _green));
      expect(_shown(tester), mid);
      clock.step(16);
      await tester.pump();
      expect((_shown(tester).r - mid.r).abs(), lessThan(0.1));
      clock.step(300);
      await tester.pump();
      expect(_shown(tester), _green);
    },
  );

  testWidgets('EasedValue with reduced motion jumps to each value', (
    tester,
  ) async {
    final clock = ManualClock(0);
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    addTearDown(engine.dispose);
    await tester.pumpWidget(_box(engine, _red, reduced: true));
    await tester.pumpWidget(_box(engine, _blue, reduced: true));
    clock.step(16);
    await tester.pump();
    expect(_shown(tester), _blue);
  });

  testWidgets(
    'GerakSwitcher swaps its child out and the next in, then lets the old one go',
    (tester) async {
      final clock = ManualClock(0);
      final engine = createEngine(clock: clock, writer: WidgetWriter());
      addTearDown(engine.dispose);
      Widget host(String label) => Directionality(
        textDirection: TextDirection.ltr,
        child: GerakSwitcher(
          engine: engine,
          ms: 200,
          child: Text(label, key: ValueKey(label)),
        ),
      );
      await tester.pumpWidget(host('Play'));
      expect(find.text('Play'), findsOneWidget);

      await tester.pumpWidget(host('Done'));
      clock.step(100);
      await tester.pump();
      expect(find.text('Play'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);

      clock.step(300);
      await tester.pump();
      await tester.pump();
      expect(find.text('Play'), findsNothing);
      expect(find.text('Done'), findsOneWidget);
    },
  );

  testWidgets(
    'a colour and a face swapping on gerak draw nothing out of place',
    (tester) async {
      final report = await checkScene(
        tester,
        () => const _Button(),
        SceneScript.parse('''
{"steps": [
  {"frame": "start"},
  {"tap": {"key": "play"}}, {"wait": 100},
  {"tap": {"key": "play"}}, {"wait": 600},
  {"frame": "end"}
]}
'''),
      );
      expect(report.clean, isTrue, reason: '$report');
    },
  );
}
