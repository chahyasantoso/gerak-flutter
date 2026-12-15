import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

final button = find.byKey(const ValueKey('gerak scrubber button'));
final track = find.byKey(const ValueKey('gerak scrubber track'));

Widget host(Timeline timeline) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.bottomCenter,
    child: SizedBox(width: 400, child: Scrubber(timeline: timeline)),
  ),
);

void main() {
  late ManualClock clock;
  late CollectingWriter<String> writer;
  late Timeline timeline;

  setUp(() {
    clock = ManualClock();
    writer = CollectingWriter(clock);
    timeline = createTimeline<String>(
      clock: clock,
      writer: writer,
      ms: 1000,
      build: (engine) => engine
          .element('box', const {'x': 0})
          .run(
            easeTo,
            EaseToParams(to: const {'x': 100}, ms: 1000, ease: Eases.linear),
          ),
    );
  });
  tearDown(() => timeline.dispose());

  testWidgets('plays and pauses from its button', (tester) async {
    await tester.pumpWidget(host(timeline));
    expect(find.bySemanticsLabel('Play'), findsOneWidget);

    await tester.tap(button);
    await tester.pump();
    expect(timeline.playing, isTrue);
    expect(find.bySemanticsLabel('Pause'), findsOneWidget);

    clock.step(250);
    await tester.pump();
    expect(find.text('250 ms'), findsOneWidget);

    await tester.tap(button);
    await tester.pump();
    expect(timeline.playing, isFalse);
    expect(find.bySemanticsLabel('Play'), findsOneWidget);
  });

  testWidgets('a tap on the track pauses and seeks there', (tester) async {
    await tester.pumpWidget(host(timeline));
    timeline.play();
    final box = tester.getRect(track);

    // The drawn track is inset by the thumb's 6 px radius at each end.
    await tester.tapAt(
      Offset(box.left + 6 + (box.width - 12) * 0.75, box.center.dy),
    );
    await tester.pump();
    expect(timeline.playing, isFalse);
    expect(timeline.time, moreOrLessEquals(750, epsilon: 0.5));
    expect(find.text('750 ms'), findsOneWidget);
    expect(writer.writes.last.pose['x'], moreOrLessEquals(75, epsilon: 1));
  });

  testWidgets('dragging seeks along, clamped to the ends', (tester) async {
    await tester.pumpWidget(host(timeline));
    final box = tester.getRect(track);

    final gesture = await tester.startGesture(
      Offset(box.left + 50, box.center.dy),
    );
    await gesture.moveBy(const Offset(100, 0));
    await tester.pump();
    final middle = timeline.time;
    expect(middle, greaterThan(0));
    await gesture.moveBy(const Offset(1000, 0));
    await tester.pump();
    expect(timeline.time, 1000);
    await gesture.moveBy(const Offset(-2000, 0));
    await tester.pump();
    expect(timeline.time, 0);
    await gesture.up();
  });

  testWidgets('reads as a slider with its time, and steps by a hundredth', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(host(timeline));
    timeline.seek(500);
    await tester.pump();

    final slider = find.bySemanticsLabel('Scene time in ms');
    expect(tester.getSemantics(slider).value, '500');
    tester.semantics.performAction(
      find.semantics.byLabel('Scene time in ms'),
      SemanticsAction.increase,
    );
    await tester.pump();
    expect(timeline.time, 510);
    semantics.dispose();
  });

  testWidgets('stops listening once removed', (tester) async {
    await tester.pumpWidget(host(timeline));
    await tester.pumpWidget(const SizedBox());
    timeline.seek(
      300,
    ); // would call setState on a gone widget if it still listened
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('follows a new timeline it is given', (tester) async {
    final other = createTimeline<String>(
      clock: clock,
      writer: CollectingWriter(clock),
      ms: 2000,
      build: (_) {},
    );
    await tester.pumpWidget(host(timeline));
    await tester.pumpWidget(host(other));
    other.seek(1200);
    await tester.pump();
    expect(find.text('1200 ms'), findsOneWidget);
    timeline.seek(100);
    await tester.pump();
    expect(find.text('1200 ms'), findsOneWidget);
    other.dispose();
  });

  testWidgets('a timeline drives Moved widgets through a WidgetWriter', (
    tester,
  ) async {
    final dot = GerakNode(name: 'dot');
    final scene = createTimeline<Object>(
      clock: clock,
      writer: WidgetWriter(),
      ms: 400,
      build: (engine) => engine
          .element(dot, const {'x': 0})
          .run(
            easeTo,
            EaseToParams(to: const {'x': 40}, ms: 400, ease: Eases.linear),
          ),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Moved(node: dot, child: const SizedBox(width: 10, height: 10)),
      ),
    );
    scene.seek(200);
    await tester.pump();
    expect(dot.pose['x'], 20);
    expect(scene.poses(), {
      'GerakNode(dot)#1': {'x': 20.0},
    });
    scene.seek(100);
    expect(dot.pose['x'], 10);
    scene.dispose();
    dot.dispose();
  });
}
