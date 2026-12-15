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

  /// The names of the cards built, in paint order: first drawn first.
  List<String> built(WidgetTester tester) => [
    for (final moved in tester.widgetList<Moved>(find.byType(Moved)))
      moved.node.name,
  ];

  /// Checks the cards paint in item order, each over every card before it, and that [has] is
  /// among them.
  void expectItemOrder(WidgetTester tester, {required int has}) {
    final names = built(tester);
    final numbers = [for (final name in names) int.parse(name.split(' ').last)];
    expect(numbers, [...numbers]..sort(), reason: 'paint order $names');
    expect(numbers.toSet().length, numbers.length);
    expect(numbers, contains(has));
  }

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
    'builds only the cards near the front, each drawn over the ones before it',
    (tester) async {
      await show(tester);
      expect(built(tester).length, lessThan(10));
      expectItemOrder(tester, has: 0);
      expect(find.text('1 of 40'), findsOneWidget);
    },
  );

  testWidgets('next, a fling and a tap turn the helix', (tester) async {
    await show(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 40'), findsOneWidget);
    expectItemOrder(tester, has: 1);

    // Later cards sit above, so a fling down brings them forward.
    await tester.fling(find.byType(HelixApp), const Offset(0, 260), 1500);
    await tester.pumpAndSettle();
    final after = int.parse(
      tester.widget<Text>(find.textContaining(' of 40')).data!.split(' ').first,
    );
    expect(after, greaterThan(4));
    expectItemOrder(tester, has: after - 1);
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

  testWidgets('cards paint in item order wherever the helix has turned', (
    tester,
  ) async {
    await show(tester);
    // Where card 1 and card 2 overlap, card 2 is drawn on top, at the front and away from it.
    var front = 0;
    for (final steps in [0, 1, 3, 6]) {
      for (var i = 0; i < steps; i++) {
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
      }
      front += steps;
      expectItemOrder(tester, has: front);
      // Part way through a drag, between two cards, too.
      final gesture = await tester.startGesture(const Offset(450, 400));
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump();
      final names = built(tester);
      final numbers = [for (final n in names) int.parse(n.split(' ').last)];
      expect(numbers, [...numbers]..sort(), reason: 'mid-drag $names');
      await gesture.up();
      await tester.pumpAndSettle();
    }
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
    expectItemOrder(tester, has: 1);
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

    // Card 2 sits above card 1 and draws over it, so a tap where they overlap, along card 2's
    // bottom edge, reaches card 2.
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
    expectItemOrder(tester, has: 0);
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
