import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show GerakNode, Moved;
import 'package:shop/src/domain/catalogue.dart';
import 'package:shop/src/motion/product_motion.dart'
    show productCloseMs, productOpenMs;
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/ui/melt_painter.dart';
import 'package:shop/src/ui/order_painter.dart';
import 'package:shop/src/ui/sky_painter.dart';
import 'package:shop/src/ui/sparkle_painter.dart';

import '../support/shop_tests.dart' show testClock;

void main() {
  testWidgets(
    'FlightLayer stays alive past route dismissal until the trailing spring lands at the card',
    (tester) async {
      final stage = ShopStage(
        drawSparkle: drawSparkle,
        drawSky: drawSky,
        drawOrder: drawOrder,
        drawMelt: drawMelt,
        initialize: () async {},
        pauseHiddenScenes: true,
        clock: testClock(tester),
      );
      addTearDown(stage.dispose);

      final cardName = GerakNode(name: 'test card name');
      final cardPrice = GerakNode(name: 'test card price');
      addTearDown(cardName.dispose);
      addTearDown(cardPrice.dispose);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              Positioned(
                left: 24,
                top: 640,
                child: Moved(
                  node: cardName,
                  child: const SizedBox(width: 180, height: 32),
                ),
              ),
              Positioned(
                left: 24,
                top: 720,
                child: Moved(
                  node: cardPrice,
                  child: const SizedBox(width: 100, height: 24),
                ),
              ),
            ],
          ),
        ),
      );

      final toy = catalogue.first;
      final product = stage.product;
      product.flyFrom(toy: toy, name: cardName, price: cardPrice);
      product.openFor(toy, size: 0);
      product.aim(name: const Offset(114, 490), price: const Offset(320, 490));
      expect(product.flight.value, isNotNull);

      // Drive the open route linearly 0 -> 1 over productOpenMs and let the flight spring settle.
      const step = Duration(microseconds: 16667);
      for (var t = 0; t <= productOpenMs + 400; t += 17) {
        product.routeTo((t / productOpenMs).clamp(0.0, 1.0));
        await tester.pump(step);
      }
      expect(product.headerName.opacity, closeTo(1.0, 0.01));
      expect(cardName.opacity, closeTo(0.0, 0.01));

      // Now close linearly 1 -> 0 over productCloseMs, then call gone() when the route dismisses.
      product.close();
      var goneCalled = false;
      var aliveRightAfterGone = false;
      var minNameVisible = 1.0;
      var minPriceVisible = 1.0;

      for (var t = 0; t <= productCloseMs + 500; t += 17) {
        final r = (1.0 - t / productCloseMs).clamp(0.0, 1.0);
        product.routeTo(r);
        if (!goneCalled && r <= 0) {
          goneCalled = true;
          product.gone();
          aliveRightAfterGone = product.flight.value != null;
        }
        await tester.pump(step);

        // On every frame of the close and its spring tail, the text must stay continuously visible
        // across header -> FlightLayer -> card with no mid-air blank gap.
        final flyerAlive = product.flight.value != null;
        final nameVis =
            product.headerName.opacity +
            (flyerAlive ? product.flyerName.opacity : 0.0) +
            cardName.opacity;
        final priceVis =
            product.headerPrice.opacity +
            (flyerAlive ? product.flyerPrice.opacity : 0.0) +
            cardPrice.opacity;
        if (nameVis < minNameVisible) minNameVisible = nameVis;
        if (priceVis < minPriceVisible) minPriceVisible = priceVis;
      }

      expect(
        aliveRightAfterGone,
        isTrue,
        reason: 'FlightLayer must not unmount while the flight spring is still mid-air',
      );
      expect(
        minNameVisible,
        greaterThanOrEqualTo(0.95),
        reason: 'Toy name must stay continuously visible through close + spring tail',
      );
      expect(
        minPriceVisible,
        greaterThanOrEqualTo(0.95),
        reason: 'Toy price must stay continuously visible through close + spring tail',
      );
      expect(
        product.flight.value,
        isNull,
        reason: 'FlightLayer must unmount once the flight spring settles at the card',
      );
      expect(cardName.opacity, closeTo(1.0, 0.01));
      expect(cardPrice.opacity, closeTo(1.0, 0.01));
    },
  );
}
