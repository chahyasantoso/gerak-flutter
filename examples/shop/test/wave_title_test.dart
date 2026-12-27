import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:shop/app.dart';
import 'package:shop/src/ui/parts/wave_title.dart';
import 'package:shop/src/ui/type.dart';

import 'support/shop_tests.dart';

Future<void> noGpu() async => throw StateError('no Flutter GPU in this test');

void main() {
  Future<void> open(WidgetTester tester, {bool? reduced}) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadSdkFonts(tester);
    await tester.pumpWidget(
      ShopApp(initialize: noGpu, reduced: reduced, clock: testClock(tester)),
    );
    await frames(tester, 1800);
  }

  WaveTitleState title(WidgetTester tester, String card) => tester.state(
    find.descendant(
      of: find.byKey(ValueKey<String>('card $card')),
      matching: find.byType(WaveTitle),
    ),
  );

  testWidgets("a swipe turns the next toy's name black letter by letter", (
    tester,
  ) async {
    await open(tester);
    final (digger, train) = ('Dig-It Digger', 'Figure-Eight Train');
    expect(title(tester, 'digger/0').inked, (from: 0, to: digger.length));
    expect(title(tester, 'train/1').inked, (from: 0, to: 0));

    await tester.drag(
      find.byKey(const ValueKey<String>('toy carousel')),
      const Offset(-260, 0),
    );
    await frames(tester, 300);
    final (:from, :to) = title(tester, 'train/1').inked;
    expect(from, 0);
    expect(to, inExclusiveRange(0, train.length), reason: 'still on its way');
    await frames(tester, 1700);
    expect(title(tester, 'train/1').inked, (from: 0, to: train.length));
  });

  testWidgets('a name in letters is set just as its plain text is', (
    tester,
  ) async {
    await open(tester);
    final plain = TextPainter(
      text: TextSpan(
        text: 'Dig-It Digger',
        style: cardNameStyle(const Color(0xFF000000)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // The name flies to its page as one text, so the two must match.
    final size = tester.getSize(find.text('Dig-It Digger'));
    expect(find.text('Dig-It Digger'), findsOneWidget);
    expect(size.width, closeTo(plain.width, 0.5));
    plain.dispose();
  });

  testWidgets("with reduced motion the toys' names do not wave", (
    tester,
  ) async {
    await open(tester, reduced: true);
    expect(find.byType(WaveTitle), findsNothing);
    expect(find.text('Dig-It Digger'), findsOneWidget);
  });
}
