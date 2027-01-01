import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:shop/app.dart';
import 'package:shop/src/domain/catalogue.dart';
import 'package:shop/src/motion/shop_stage.dart' show indexLineWidth;

import 'support/shop_tests.dart';

Future<void> _noGpu() async => throw StateError('no Flutter GPU in this test');

void main() {
  testWidgets('the red line stands right under the chosen topic', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(430, 932)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadSdkFonts(tester);
    await tester.pumpWidget(
      ShopApp(initialize: _noGpu, night: true, clock: testClock(tester)),
    );
    await frames(tester, 1800);
    final line = find.byWidgetPredicate(
      (widget) =>
          widget is SizedBox &&
          widget.height == 2 &&
          widget.width == indexLineWidth,
    );
    for (final category in ToyCategory.values) {
      final chip = find.byKey(ValueKey<String>('chip ${category.name}'));
      await tester.tap(chip);
      await frames(tester, 1200);
      final word = tester.getRect(
        find.descendant(of: chip, matching: find.byType(Text)),
      );
      final under = tester.getRect(line);
      expect(under.left, closeTo(word.left, 1), reason: category.name);
      expect(under.right, closeTo(word.right, 3), reason: category.name);
    }
  });
}
