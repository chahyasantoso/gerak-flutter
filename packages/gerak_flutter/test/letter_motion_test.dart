import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart' show fadeLetters;
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

/// A title that cycles through [titles] on a tap.
class _Titles extends StatefulWidget {
  final List<String> titles;
  const _Titles(this.titles);

  @override
  State<_Titles> createState() => _TitlesState();
}

class _TitlesState extends State<_Titles> {
  late final engine = createEngine<Object>(
    clock: FrameClock(),
    writer: WidgetWriter(),
  );
  var _at = 0;

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: GestureDetector(
      key: const ValueKey('next'),
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _at = (_at + 1) % widget.titles.length),
      child: Center(
        child: SizedBox(
          width: 300,
          height: 60,
          child: SwapText(
            widget.titles[_at],
            engine: engine,
            name: 'title',
            style: const TextStyle(fontSize: 32, color: Color(0xFF000000)),
          ),
        ),
      ),
    ),
  );
}

/// A name field on a plain WidgetsApp: no Material anywhere.
class _Name extends StatefulWidget {
  final String start;
  const _Name({this.start = ''});

  @override
  State<_Name> createState() => _NameState();
}

class _NameState extends State<_Name> {
  late final engine = createEngine<Object>(
    clock: FrameClock(),
    writer: WidgetWriter(),
  );
  late var _name = widget.start;

  @override
  void dispose() {
    engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WidgetsApp(
    color: const Color(0xFFFFFFFF),
    builder: (context, _) => Center(
      child: SizedBox(
        width: 320,
        height: 60,
        child: TypedText(
          text: _name,
          onChanged: (value) => setState(() => _name = value),
          engine: engine,
          style: const TextStyle(fontSize: 30, color: Color(0xFF000000)),
          caret: const Color(0xFF3366CC),
          hint: 'Name',
          fieldKey: const ValueKey('name'),
        ),
      ),
    ),
  );
}

Set<String> _letterNames(WidgetTester tester) => {
  for (final moved in tester.widgetList<Moved>(find.byType(Moved)))
    if (moved.node.state == NodeState.placed) moved.node.name,
};

void main() {
  testWidgets(
    'SwapText swaps one title for the next, letter by letter, cleanly',
    (tester) async {
      final report = await checkScene(
        tester,
        () => const _Titles(['Back day', 'Legs and core']),
        SceneScript.parse('''
{"steps": [{"wait": 900}, {"frame": "first"}, {"tap": {"key": "next"}}, {"wait": 300},
  {"frame": "swapping"}, {"wait": 1200}, {"frame": "second"}]}
'''),
      );
      expect(report.clean, isTrue, reason: '$report');
      expect(report.moved, greaterThanOrEqualTo(10));
    },
  );

  testWidgets(
    'SwapText takes the old letters out of the tree once they are gone',
    (tester) async {
      await tester.pumpWidget(const _Titles(['Ab', 'Cde']));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(const ValueKey('next')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('A'), findsOneWidget, reason: 'still leaving');
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.text('A'), findsNothing);
      expect(find.text('C'), findsOneWidget);
      expect(
        _letterNames(tester),
        containsAll(['title 0', 'title 1', 'title 2']),
      );
    },
  );

  testWidgets(
    'TypedText types on a plain WidgetsApp, its letters dropping in cleanly',
    (tester) async {
      final report = await checkScene(
        tester,
        () => const _Name(),
        SceneScript.parse('''
{"steps": [{"type": {"key": "name"}, "text": "Squat", "ms": 600}, {"wait": 900},
  {"frame": "typed"}]}
'''),
      );
      expect(report.clean, isTrue, reason: '$report');
      expect(report.moved, greaterThanOrEqualTo(5));
    },
  );

  testWidgets('an edit in the middle moves only the letters it changes', (
    tester,
  ) async {
    await tester.pumpWidget(const _Name(start: 'Bench'));
    await tester.showKeyboard(find.byKey(const ValueKey('name')));
    final before = _letterNames(tester);
    expect(before, {
      'letter 0',
      'letter 1',
      'letter 2',
      'letter 3',
      'letter 4',
    });
    // "Bench" to "Brunch": "e" goes, "ru" comes, the rest stay.
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Brunch',
        selection: TextSelection.collapsed(offset: 3),
      ),
    );
    await tester.pump();
    final after = _letterNames(tester);
    expect(after.difference(before), hasLength(2), reason: 'r and u are new');
    final writes = {
      for (final m in tester.widgetList<Moved>(find.byType(Moved)))
        m.node.name: m.node.writes,
    };
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final settled = _letterNames(tester);
    expect(settled, hasLength(6));
    expect(settled.intersection(before), {
      'letter 0',
      'letter 2',
      'letter 3',
      'letter 4',
    }, reason: 'the e has fallen away and is gone from the tree');
    for (final name in ['letter 0', 'letter 2', 'letter 3', 'letter 4']) {
      final node = tester
          .widgetList<Moved>(find.byType(Moved))
          .firstWhere((m) => m.node.name == name)
          .node;
      expect(node.writes, writes[name], reason: '$name stood still');
    }
  });

  testWidgets('the caret follows the field cursor', (tester) async {
    await tester.pumpWidget(const _Name(start: 'Row'));
    await tester.showKeyboard(find.byKey(const ValueKey('name')));
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Row',
        selection: TextSelection.collapsed(offset: 1),
      ),
    );
    await tester.pump();
    final caret = tester.getRect(find.byType(OverflowBox).last);
    final r = tester.getRect(find.text('R'));
    final o = tester.getRect(find.text('o'));
    expect(caret.center.dx, closeTo(r.right, 2));
    expect(caret.center.dx, lessThan(o.center.dx));
  });

  testWidgets('a LetterMoves preset can be swapped in', (tester) async {
    final engine = createEngine<GerakNode>(
      clock: FrameClock(),
      writer: WidgetWriter(),
    );
    addTearDown(engine.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SwapText('Hi', engine: engine, moves: fadeLetters, enter: false),
      ),
    );
    expect(
      tester
          .widgetList<Moved>(find.byType(Moved))
          .every((m) => m.node.opacity == 1),
      isTrue,
    );
  });

  testWidgets('a left-aligned SwapText swaps on its left edge', (tester) async {
    final engine = createEngine<Object>(
      clock: FrameClock(),
      writer: WidgetWriter(),
    );
    addTearDown(engine.dispose);
    Widget title(String text) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SwapText(
          text,
          engine: engine,
          enter: false,
          textAlign: TextAlign.start,
          style: const TextStyle(fontSize: 20),
        ),
      ),
    );
    await tester.pumpWidget(title('A long first title'));
    await tester.pumpWidget(title('Short'));
    await tester.pump();
    // The new text's first letter sits where the old one's did, not in the middle.
    expect(find.byType(SplitText), findsNWidgets(2));
    final left = [
      for (final split in find.byType(SplitText).evaluate())
        tester.getTopLeft(find.byWidget(split.widget)).dx,
    ];
    expect(left[0], left[1]);
    await tester.pump(const Duration(seconds: 2));
  });
}
