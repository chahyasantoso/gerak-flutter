import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:provider/provider.dart';
import 'package:shop/app.dart';
import 'package:shop/src/domain/checkout.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/state/shop_controller.dart';
import 'package:shop/src/ui/shop_page.dart';

import 'support/shop_tests.dart';

// After an order placed from a product page, Back to the shop closes the product page, the sack
// and the checkout at once. The pages under the top one leave with no animation of their own, so
// each stage has to be told: else the toy stays lifted off the shelf and the shop front stays hidden.
void main() {
  Future<void> noGpu() async => throw StateError('no Flutter GPU in this test');

  for (final calm in [false, true]) {
    testWidgets(
      'after an order from a product page, the shop front comes back${calm ? ', reduced motion' : ''}',
      (tester) async {
        // The app's own fonts, as on a phone: the test font's wide boxes overflow the masthead.
        await loadSdkFonts(tester);
        insets(tester, 47, 34);
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1;
        final clock = testClock(tester);
        await tester.pumpWidget(
          ShopApp(
            initialize: noGpu,
            night: true,
            clock: clock,
            form: orderForm,
            reduced: calm,
          ),
        );
        await frames(tester, 1800);
        final page = tester.element(find.byType(ShopPage));
        final shop = page.read<ShopController>();
        final stage = page.read<ShopStage>();
        Finder key(String name) => find.byKey(ValueKey<String>(name));

        await tester.tap(key('look closer digger'));
        await frames(tester, 1000);
        await tester.tap(key('add to sack'));
        await frames(tester, 600);
        await tester.tap(key('product sack'));
        await frames(tester, 900);
        await tester.tap(key('checkout'));
        await frames(tester, 800);
        await tester.tap(key('next'));
        await frames(tester, 800);
        await tester.tap(key('next'));
        await frames(tester, 800);
        expect(shop.state.checkout?.step, CheckoutStep.review);
        await tester.tap(key('place order'));
        await frames(tester, placingMs + 4000);
        await tester.tap(key('back to the shop'));
        await frames(tester, 1600);

        expect(shop.state.open, isNull);
        expect(
          stage.product.open,
          isNull,
          reason: 'the toy went back to the shelf',
        );
        expect(
          stage.product.route,
          0,
          reason: 'the product view let go of the shelf',
        );
        expect(stage.sack.busy, isFalse);
        expect(stage.checkout.busy, isFalse);
        expect(
          stage.checkout.steps.value.current,
          0,
          reason: 'the step bar reset to Delivery for the next checkout',
        );

        // The shop front works again: the same toy's page opens once more.
        await tester.tap(key('look closer digger'));
        await frames(tester, 1000);
        expect(shop.state.open, 'digger');
        expect(stage.product.open?.id, 'digger');
        expect(stage.product.route, 1);
      },
    );

    testWidgets(
      'after an order from the sack button on the shelf, the sack opens again${calm ? ', reduced motion' : ''}',
      (tester) async {
        await loadSdkFonts(tester);
        insets(tester, 47, 34);
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1;
        final clock = testClock(tester);
        await tester.pumpWidget(
          ShopApp(
            initialize: noGpu,
            night: true,
            clock: clock,
            form: orderForm,
            reduced: calm,
          ),
        );
        await frames(tester, 1800);
        final page = tester.element(find.byType(ShopPage));
        final shop = page.read<ShopController>();
        final stage = page.read<ShopStage>();
        Finder key(String name) => find.byKey(ValueKey<String>(name));

        await tester.tap(key('look closer digger'));
        await frames(tester, 1000);
        await tester.tap(key('add to sack'));
        await frames(tester, 2000);
        await tester.tap(key('product back'));
        await frames(tester, 1200);
        expect(stage.product.open, isNull);
        await tester.tap(key('sack button'));
        await frames(tester, 900);
        await tester.tap(key('checkout'));
        await frames(tester, 800);
        await tester.tap(key('next'));
        await frames(tester, 800);
        await tester.tap(key('next'));
        await frames(tester, 800);
        expect(shop.state.checkout?.step, CheckoutStep.review);
        await tester.tap(key('place order'));
        await frames(tester, placingMs + 4000);
        await tester.tap(key('back to the shop'));
        await frames(tester, 1600);

        expect(shop.state.sack, isFalse);
        expect(stage.sack.busy, isFalse, reason: 'the sack page went');
        expect(stage.checkout.busy, isFalse);

        // The sack button opens the (now empty) sack again.
        await tester.tap(key('sack button'));
        await frames(tester, 900);
        expect(shop.state.sack, isTrue);
        expect(stage.sack.busy, isTrue);
      },
    );
  }
}
