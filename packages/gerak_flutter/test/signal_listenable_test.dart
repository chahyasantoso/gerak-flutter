import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

final class _Bar extends CustomPainter {
  _Bar(this.signals, this.painted) : super(repaint: signals);

  final SignalListenable signals;
  final List<List<double>> painted;

  @override
  void paint(Canvas canvas, Size size) => painted.add(signals.values);

  @override
  bool shouldRepaint(_Bar old) => false;
}

void main() {
  late ManualClock clock;
  late Engine<GerakNode> engine;
  setUp(() {
    clock = ManualClock();
    engine = createEngine(clock: clock, writer: WidgetWriter());
  });
  tearDown(() => engine.dispose());

  test('tells once a frame in which any of its signals changed', () {
    final turn = engine.value(0);
    final near = engine.value(5);
    final signals = SignalListenable(engine, [turn, near]);
    var heard = 0;
    signals.addListener(() => heard += 1);
    clock.step(16);
    expect(heard, 0, reason: 'nothing changed since it was listened to');

    turn
      ..set(1)
      ..set(2);
    near.set(4);
    expect(heard, 0);
    clock.step(16);
    expect(heard, 1);
    expect(signals.values, [2, 4]);
    clock.step(16);
    expect(heard, 1);
  });

  test('tells of a change made before the first frame', () {
    final turn = engine.value(0);
    final signals = SignalListenable(engine, [turn]);
    var heard = 0;
    signals.addListener(() => heard += 1);
    turn.set(1);
    clock.step(16);
    expect(heard, 1);
  });

  test('watches only while somebody listens', () {
    final turn = engine.value(0);
    final signals = SignalListenable(engine, [turn]);
    var first = 0;
    var second = 0;
    void hearFirst() => first += 1;
    void hearSecond() => second += 1;
    signals
      ..addListener(hearFirst)
      ..addListener(hearSecond)
      ..removeListener(hearFirst);
    turn.set(1);
    clock.step(16);
    expect((first, second), (0, 1));

    signals.removeListener(hearSecond);
    turn.set(2);
    clock.step(16);
    signals.addListener(hearFirst);
    expect(signals.values, [2]);
    turn.set(3);
    clock.step(16);
    expect((first, second), (1, 1));
  });

  test('lets the engine sleep once nobody listens', () {
    final time = SignalListenable(engine, [engine.time()]);
    void hear() {}
    time.addListener(hear);
    clock.step(16);
    expect(clock.pending(), isTrue);
    time.removeListener(hear);
    clock.step(16);
    expect(clock.pending(), isFalse);
  });

  testWidgets('repaints a painter without a build', (tester) async {
    final turn = engine.value(0);
    final painted = <List<double>>[];
    final signals = SignalListenable(engine, [turn]);
    await tester.pumpWidget(CustomPaint(painter: _Bar(signals, painted)));
    turn.set(3);
    clock.step(16);
    await tester.pump();
    await tester.pump();
    expect(painted, [
      [0],
      [3],
    ]);
  });

  testWidgets('can be listened to as a widget is built', (tester) async {
    final turn = engine.value(0);
    final signals = SignalListenable(engine, [turn]);
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: signals,
        builder: (_, _) =>
            Text('${signals.values.single}', textDirection: TextDirection.ltr),
      ),
    );
    expect(find.text('0.0'), findsOneWidget);
    turn.set(7);
    clock.step(16);
    await tester.pump();
    expect(find.text('7.0'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    turn.set(8);
    clock.step(16);
    expect(tester.takeException(), isNull);
  });
}
