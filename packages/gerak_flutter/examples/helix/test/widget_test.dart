import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Card;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:helix/app.dart';
import 'package:helix/src/state/card_shape.dart';
import 'package:helix/src/ui/curved/bent_mesh.dart';
import 'package:helix/src/ui/curved/curved_card_layer.dart';
import 'package:helix/src/ui/helix_cards.dart';
import 'package:helix/src/ui/parts/card_face.dart';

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

  Future<void> show(
    WidgetTester tester, {
    CardShape shape = CardShape.flat,
  }) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(HelixApp(clock: clock, count: 40, shape: shape));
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

    // Later cards sit above, so a fling down brings them forward.
    await tester.fling(find.byType(HelixApp), const Offset(0, 260), 1500);
    await tester.pumpAndSettle();
    final after = int.parse(
      tester.widget<Text>(find.textContaining(' of 40')).data!.split(' ').first,
    );
    expect(after, greaterThan(4));
    expect(built(tester).last, 'card ${after - 1}');
    expect(built(tester), isNot(contains('card 0')));

    // The card just above the front comes forward when tapped. The front card covers its bottom,
    // so tap the strip along its top edge.
    final above = tester.getRect(
      find.ancestor(
        of: find.text('Card ${after + 1}'),
        matching: find.byType(Card),
      ),
    );
    await tester.tapAt(Offset(above.center.dx, above.top + 8));
    await tester.pumpAndSettle();
    expect(find.text('${after + 1} of 40'), findsOneWidget);
  });

  testWidgets('card 2 sits above card 1', (tester) async {
    await show(tester);
    Rect card(int n) => tester.getRect(
      find.ancestor(of: find.text('Card $n'), matching: find.byType(Card)),
    );
    expect(card(2).center.dy, lessThan(card(1).center.dy));
    expect(card(3).center.dy, lessThan(card(2).center.dy));
  });

  testWidgets('the controls wrap on a narrow window instead of overflowing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      HelixApp(clock: clock, count: 40, shape: CardShape.flat),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // The buttons are all there, on more than one line.
    final previous = tester.getRect(find.text('Previous'));
    final curved = tester.getRect(find.text('Curved'));
    expect(curved.top, greaterThan(previous.top));
    await tester.tap(find.text('Tour'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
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

  /// The screen point at [spot] on the bent card with item [index].
  Offset onBentCard(WidgetTester tester, int index, Offset spot) {
    final layer = find.byType(CurvedCardLayer);
    final card = tester
        .widget<HelixCards>(find.byType(HelixCards))
        .cards
        .firstWhere((c) => c.index == index);
    final mesh = BentMesh(CardFace.size, radius: 240);
    final matrix = cardMatrix(
      layer: tester.getSize(layer),
      card: CardFace.size,
      node: card.node.transform,
      distance: 900,
    );
    return tester.getTopLeft(layer) +
        projectPoint(matrix, mesh.bend(spot, CardFace.size.width / 2));
  }

  testWidgets('curved cards are drawn bent, and a tap on one reaches it', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await show(tester, shape: CardShape.curved);
    expect(find.byType(CurvedCardLayer), findsOneWidget);
    expect(find.byType(Moved), findsNothing);
    expect(find.text('1 of 40'), findsOneWidget);
    expect(find.semantics.byLabel('Item 1'), findsOne);
    semantics.dispose();

    // The card below the front shows along its bottom edge, past the front card.
    final below = onBentCard(
      tester,
      1,
      Offset(CardFace.size.width / 2, CardFace.size.height - 10),
    );
    await tester.tapAt(below);
    await tester.pumpAndSettle();
    expect(find.text('2 of 40'), findsOneWidget);

    // Next and a fling still turn it.
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('3 of 40'), findsOneWidget);
    await tester.fling(find.byType(HelixApp), const Offset(0, -260), 1500);
    await tester.pumpAndSettle();
    expect(find.text('3 of 40'), findsNothing);
  });

  testWidgets('the switch turns the cards flat and back', (tester) async {
    await show(tester, shape: CardShape.curved);
    await tester.tap(find.text('Flat'));
    await tester.pumpAndSettle();
    expect(find.byType(CurvedCardLayer), findsNothing);
    expect(built(tester).last, 'card 0');
    await tester.tap(find.text('Curved'));
    await tester.pumpAndSettle();
    expect(find.byType(CurvedCardLayer), findsOneWidget);
  });

  testWidgets('a tour plays with curved cards', (tester) async {
    await show(tester, shape: CardShape.curved);
    await tester.tap(find.text('Tour'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byType(CurvedCardLayer), findsOneWidget);
    await tester.tap(find.text('End tour'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 40'), findsOneWidget);
  });
}
