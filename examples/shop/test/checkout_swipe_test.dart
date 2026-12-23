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

Future<void> _noGpu() async => throw StateError('no Flutter GPU in this test');

/// On the first step's heading: a sideways drag on a text field moves its cursor instead.
Offset _onHeading(WidgetTester tester) =>
    Offset(360, tester.getCenter(find.text('WHERE IT GOES')).dy);

Finder _key(String name) => find.byKey(ValueKey<String>(name));

/// Opens the checkout on [form], with one digger in the sack.
Future<({ShopController shop, ShopStage stage})> _openCheckout(
  WidgetTester tester, {
  CheckoutForm? form,
  bool reduced = false,
}) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await loadSdkFonts(tester);
  final clock = testClock(tester);
  await tester.pumpWidget(
    ShopApp(
      initialize: _noGpu,
      night: true,
      clock: clock,
      form: form,
      reduced: reduced,
    ),
  );
  await frames(tester, 1800);
  final page = tester.element(find.byType(ShopPage));
  final shop = page.read<ShopController>();
  shop.openProduct('digger');
  await frames(tester, 1000);
  shop.addToBag();
  shop.openSack();
  await frames(tester, 900);
  await tester.tap(_key('checkout'));
  await frames(tester, 900);
  return (shop: shop, stage: page.read<ShopStage>());
}

void main() {
  for (final reduced in [false, true]) {
    final how = reduced ? ' with reduced motion' : '';

    testWidgets('an empty form cannot be swiped past$how', (tester) async {
      final (:shop, :stage) = await _openCheckout(tester, reduced: reduced);
      final pages = stage.activeCheckout!.pages;

      // Slowly, and never past the first page while the finger is down.
      final finger = await tester.startGesture(_onHeading(tester));
      for (var i = 0; i < 30; i++) {
        await finger.moveBy(const Offset(-10, 0));
        await tester.pump(const Duration(milliseconds: 16));
        expect(pages.page, closeTo(0, 0.001));
      }
      await finger.up();
      await frames(tester, 900);
      expect(pages.page, closeTo(0, 0.001));
      expect(shop.state.checkout?.step, CheckoutStep.delivery);
      expect(find.text('Enter your name'), findsOneWidget);

      // Nor with one flick after another.
      for (var i = 0; i < 3; i++) {
        await tester.flingFrom(_onHeading(tester), const Offset(-250, 0), 2500);
        await tester.pump(const Duration(milliseconds: 60));
      }
      await frames(tester, 900);
      expect(pages.page, closeTo(0, 0.001));
      expect(shop.state.checkout?.step, CheckoutStep.delivery);
    });
  }

  testWidgets('a right delivery swipes on, but not past an empty card', (
    tester,
  ) async {
    final (:shop, :stage) = await _openCheckout(
      tester,
      form: const CheckoutForm(
        values: {
          Field.name: 'Ada',
          Field.address: '1 Snowdrift Lane',
          Field.town: 'Frostbury',
          Field.postcode: 'FB1 2XM',
        },
      ),
    );
    final pages = stage.activeCheckout!.pages;
    const from = Offset(360, 222);
    await tester.flingFrom(from, const Offset(-250, 0), 1500);
    await frames(tester, 900);
    expect(shop.state.checkout?.step, CheckoutStep.payment);
    expect(pages.page, closeTo(1, 0.001));
    expect(shop.state.checkout?.problems, isEmpty);

    await tester.flingFrom(from, const Offset(-250, 0), 1500);
    await frames(tester, 900);
    expect(shop.state.checkout?.step, CheckoutStep.payment);
    expect(pages.page, closeTo(1, 0.001));
    expect(find.text('Enter the card number'), findsOneWidget);

    // Back is always free.
    await tester.flingFrom(const Offset(60, 222), const Offset(250, 0), 1500);
    await frames(tester, 900);
    expect(shop.state.checkout?.step, CheckoutStep.delivery);
    expect(pages.page, closeTo(0, 0.001));
  });

  for (final reduced in [false, true]) {
    final how = reduced ? ' with reduced motion' : '';

    testWidgets('a second quick tap on Next is not for the next step$how', (
      tester,
    ) async {
      final (:shop, stage: _) = await _openCheckout(
        tester,
        reduced: reduced,
        form: const CheckoutForm(
          values: {
            Field.name: 'Ada',
            Field.address: '1 Snowdrift Lane',
            Field.town: 'Frostbury',
            Field.postcode: 'FB1 2XM',
          },
          payBy: PayBy.qris,
        ),
      );
      final next = tester.getCenter(_key('next'));

      // Before the first tap's step is built, and as the pages go there.
      await tester.tapAt(next);
      await tester.tapAt(next);
      await frames(tester, 100);
      await tester.tapAt(next);
      await frames(tester, 600);
      expect(shop.state.checkout?.step, CheckoutStep.payment);

      // At rest it goes on, and a quick second tap does not place the order.
      await tester.tapAt(next);
      await frames(tester, 100);
      await tester.tapAt(next);
      await frames(tester, 600);
      expect(shop.state.checkout?.step, CheckoutStep.review);
      expect(shop.state.checkout?.scanning, isFalse);
      await tester.tap(_key('place order'));
      await frames(tester, 100);
      expect(shop.state.checkout?.scanning, isTrue);
      shop.cancelQris();
      await frames(tester, 900);
    });
  }
}
