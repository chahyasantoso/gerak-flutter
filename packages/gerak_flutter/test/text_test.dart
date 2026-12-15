import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

const style = TextStyle(fontSize: 20, height: 1);

Widget host(Widget child, {double width = 400}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(width: width, child: child),
  ),
);

/// The top-left of each piece's own text, in the order of the split.
List<Offset> placesOf(WidgetTester tester, TextSplit split) => [
  for (final node in split.nodes)
    tester.getTopLeft(
      find.descendant(
        of: find.byWidgetPredicate((w) => w is Moved && w.node == node),
        matching: find.byType(Text),
      ),
    ),
];

void main() {
  group('splitText', () {
    test('cuts letters by grapheme, so emoji and accents stay whole', () {
      final split = splitText('Hé 👍🏽!');
      expect(split.pieces.map((p) => p.text), ['H', 'é', '👍🏽', '!']);
      for (final piece in split.pieces) {
        expect(piece.range.textInside(split.text), piece.text);
      }
      split.dispose();
    });

    test('keeps a combining accent with its letter', () {
      final split = splitText('éa');
      expect(split.pieces.map((p) => p.text), ['é', 'a']);
      split.dispose();
    });

    test('cuts words, folding runs of white space and trimming the ends', () {
      final split = splitText('  one \n two\tthree  ', by: SplitTextBy.words);
      expect(split.text, 'one two three');
      expect(split.pieces.map((p) => p.text), ['one', 'two', 'three']);
      expect(split.pieces.map((p) => p.range.start), [0, 4, 8]);
      split.dispose();
    });

    test('names each node after its place', () {
      final split = splitText('ab', name: 'title');
      expect(split.nodes.map((n) => n.name), ['title 0', 'title 1']);
      split.dispose();
    });

    test('gives nothing for blank text', () {
      final split = splitText(' \n ');
      expect(split.text, '');
      expect(split.pieces, isEmpty);
    });
  });

  group('SplitText', () {
    testWidgets('places each letter where the full layout put it', (
      tester,
    ) async {
      final split = splitText('AVA Wave');
      await tester.pumpWidget(host(SplitText(split, style: style)));

      final layout = TextPainter(
        text: TextSpan(text: split.text, style: style),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 400);
      final places = placesOf(tester, split);
      for (final (i, piece) in split.pieces.indexed) {
        final caret = layout.getOffsetForCaret(
          TextPosition(offset: piece.range.start),
          Rect.zero,
        );
        expect(places[i].dx, moreOrLessEquals(caret.dx, epsilon: 0.01));
        expect(places[i].dy, moreOrLessEquals(0, epsilon: 0.01));
      }
      layout.dispose();
      split.dispose();
    });

    testWidgets('breaks lines where the full text breaks', (tester) async {
      final split = splitText('one two three four', by: SplitTextBy.words);
      // Ahem-like test font: each glyph is fontSize wide, so 'one two' fits 140 and 'three' does not.
      await tester.pumpWidget(host(SplitText(split, style: style), width: 150));

      final places = placesOf(tester, split);
      expect(places[0], const Offset(0, 0));
      expect(places[1].dy, 0);
      expect(places[2], const Offset(0, 20));
      expect(places[3].dy, 40);
      expect(tester.getSize(find.byType(SplitText)), const Size(150, 60));
      split.dispose();
    });

    testWidgets('sizes itself like the text and centres lines', (tester) async {
      final split = splitText('ab');
      await tester.pumpWidget(
        host(SplitText(split, style: style, textAlign: TextAlign.center)),
      );
      // A SizedBox gives tight width, so the text fills it and centres: 'ab' is 40 wide in 400.
      expect(placesOf(tester, split).first.dx, 180);
      split.dispose();
    });

    testWidgets('drops pieces past maxLines', (tester) async {
      final split = splitText('one two three', by: SplitTextBy.words);
      await tester.pumpWidget(
        host(SplitText(split, style: style, maxLines: 1), width: 150),
      );
      expect(find.byType(Moved), findsNWidgets(2));
      split.dispose();
    });

    testWidgets('moves a piece by its node', (tester) async {
      final split = splitText('hi');
      final engine = createEngine(clock: ManualClock(), writer: WidgetWriter());
      await tester.pumpWidget(host(SplitText(split, style: style)));
      final before = placesOf(tester, split)[1];

      engine.element(split.nodes[1], const {'y': -30});
      await tester.pump();
      expect(placesOf(tester, split)[1], before.translate(0, -30));
      split.dispose();
    });

    testWidgets('reads as one label and hides the pieces', (tester) async {
      final semantics = tester.ensureSemantics();
      final split = splitText('Cookie  jar');
      await tester.pumpWidget(host(SplitText(split, style: style)));

      expect(find.bySemanticsLabel('Cookie jar'), findsOneWidget);
      expect(find.bySemanticsLabel('C'), findsNothing);
      semantics.dispose();
      split.dispose();
    });
  });
}
