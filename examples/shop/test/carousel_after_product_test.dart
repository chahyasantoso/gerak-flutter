import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:provider/provider.dart';
import 'package:shop/app.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/ui/shop_page.dart';

import 'support/shop_tests.dart';

Future<void> noGpu() async => throw StateError('no Flutter GPU in this test');

void main() {
  testWidgets(
    'a product page opened from a card off the first page closes back to that card, '
    'still in the middle and not faded',
    (tester) async {
      tester.view
        ..physicalSize = const Size(412, 915)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // The app's own fonts: the test font's wide boxes overflow the card's price row.
      await loadSdkFonts(tester);
      Finder key(String name) => find.byKey(ValueKey<String>(name));

      await tester.pumpWidget(
        ShopApp(initialize: noGpu, night: true, clock: testClock(tester)),
      );
      await frames(tester, 1800);
      final stage = tester.element(find.byType(ShopPage)).read<ShopStage>();

      // Back past the first card: the Wind-up Robot comes to the middle.
      await tester.drag(key('toy carousel'), const Offset(260, 0));
      await frames(tester, 1000);
      expect(stage.centreToy, 'robot');
      expect(stage.centre.value, -1);

      await tester.tap(key('look closer robot'));
      await frames(tester, 1000);
      await tester.tap(key('product back'));
      await frames(tester, 1200);

      // The carousel kept its page: the robot's card is still the one in the middle.
      expect(stage.product.busy, isFalse);
      expect(stage.centreToy, 'robot');
      expect(stage.centre.value, -1);
      final card = key('card robot/-1');
      expect(card, findsOneWidget);
      expect(tester.getCenter(card).dx, closeTo(412 / 2, 12));

      // And its name shows in full ink, not faded as a card to the side.
      final title = tester.widget<Text>(
        find.descendant(of: card, matching: find.text('Wind-up Robot')),
      );
      expect(title.style?.color?.a, closeTo(1.0, 0.02));
    },
  );
}
