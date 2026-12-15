import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Card;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:helix/app.dart';

void main() {
  late FrameClock clock;

  setUp(() {
    clock = FrameClock(
      now: () =>
          TestWidgetsFlutterBinding
              .instance
              .currentSystemFrameTimeStamp
              .inMicroseconds /
          1000,
    );
  });

  /// The item numbers of the cards built, front to back.
  List<String> built(WidgetTester tester) => [
    for (final moved in tester.widgetList<Moved>(find.byType(Moved)))
      moved.node.name,
  ];

  Future<void> show(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HelixApp(clock: clock, count: 40));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'builds only the cards near the front, with the front card on top',
    (tester) async {
      await show(tester);
      final names = built(tester);
      expect(names.length, lessThan(10));
      // DepthStack paints far to near, so the front card comes last.
      expect(names.last, 'card 0');
      expect(find.text('1 of 40'), findsOneWidget);
    },
  );

  testWidgets('next, a fling and a tap turn the helix', (tester) async {
    await show(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 40'), findsOneWidget);
    expect(built(tester).last, 'card 1');

    await tester.fling(find.byType(HelixApp), const Offset(0, -260), 1500);
    await tester.pumpAndSettle();
    final after = int.parse(
      tester.widget<Text>(find.textContaining(' of 40')).data!.split(' ').first,
    );
    expect(after, greaterThan(4));
    expect(built(tester).last, 'card ${after - 1}');
    expect(built(tester), isNot(contains('card 0')));

    // The card just below the front comes forward when tapped. The front card covers its top, so
    // tap the strip along its bottom edge.
    final below = tester.getRect(
      find.ancestor(
        of: find.text('Card ${after + 1}'),
        matching: find.byType(Card),
      ),
    );
    await tester.tapAt(Offset(below.center.dx, below.bottom - 8));
    await tester.pumpAndSettle();
    expect(find.text('${after + 1} of 40'), findsOneWidget);
  });

  testWidgets('a tour shows the scrubber, plays on, and ends where it began', (
    tester,
  ) async {
    await show(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tour'));
    await tester.pump();
    expect(find.byType(Scrubber), findsOneWidget);
    expect(find.text('End tour'), findsOneWidget);
    expect(built(tester).every((n) => n.startsWith('tour card')), isTrue);

    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining(' ms'), findsOneWidget);

    await tester.tap(find.text('End tour'));
    await tester.pumpAndSettle();
    expect(find.byType(Scrubber), findsNothing);
    expect(find.text('2 of 40'), findsOneWidget);
    expect(built(tester).last, 'card 1');
  });
}
