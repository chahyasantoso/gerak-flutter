import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show FrameClock;
import 'package:shop/src/domain/catalogue.dart';
import 'package:shop/src/domain/shop_effect.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/ui/melt_painter.dart';
import 'package:shop/src/ui/order_painter.dart';
import 'package:shop/src/ui/sky_painter.dart';
import 'package:shop/src/ui/sparkle_painter.dart';

import '../support/shop_tests.dart' show testClock;

/// A stage that paces its 3D views as on a phone, with no 3D loaded.
ShopStage _stage([FrameClock? clock]) => ShopStage(
  drawSparkle: drawSparkle,
  drawSky: drawSky,
  drawOrder: drawOrder,
  drawMelt: drawMelt,
  initialize: () async {},
  pauseHiddenScenes: true,
  clock: clock,
);

void main() {
  group('the 3D views under a sheet', () {
    testWidgets(
      'keep their picture from the moment the sack starts to open until it has gone',
      (tester) async {
        final stage = _stage();
        addTearDown(stage.dispose);
        expect(stage.shelfTicking.value, isTrue);
        expect(stage.ambient.running, isTrue);

        stage.play(const SackOpen(overProduct: false));
        expect(stage.shelfTicking.value, isFalse);
        expect(stage.ambient.running, isFalse);

        for (final t in [0.2, 0.7, 1.0, 0.9, 0.3]) {
          stage.activeSack!.routeTo(t);
          expect(stage.shelfTicking.value, isFalse, reason: 'at $t');
          expect(stage.ambient.running, isFalse, reason: 'at $t');
        }

        // The sheet has gone: the shelf draws again, and its lights and idle go on from where they
        // stopped.
        stage.activeSack!.gone();
        expect(stage.shelfTicking.value, isTrue);
        expect(stage.ambient.running, isTrue);
      },
    );

    testWidgets(
      'keep it while a swipe pulls the sheet down and lets it back up',
      (tester) async {
        final stage = _stage();
        addTearDown(stage.dispose);
        stage.play(const SackOpen(overProduct: false));
        stage.activeSack!.routeTo(1);

        for (final t in [0.8, 0.95, 1.0]) {
          stage.activeSack!.routeTo(t);
          expect(stage.shelfTicking.value, isFalse, reason: 'at $t');
        }
      },
    );

    testWidgets(
      'keep it while the checkout opens over the sack and goes back to it',
      (tester) async {
        final stage = _stage();
        addTearDown(stage.dispose);
        stage.play(const SackOpen(overProduct: false));
        stage.activeSack!.routeTo(1);
        stage.play(const CheckoutOpen(total: 349000));
        stage.activeCheckout!.routeTo(0.5);
        stage.activeCheckout!.routeTo(1);
        expect(stage.shelfTicking.value, isFalse);

        // Back to the sack, which is still open over the shop.
        stage.activeCheckout!.routeTo(0.4);
        stage.activeCheckout!.gone();
        expect(stage.shelfTicking.value, isFalse);
        expect(stage.ambient.running, isFalse);

        stage.activeSack!.routeTo(0.6);
        expect(stage.shelfTicking.value, isFalse);
        stage.activeSack!.gone();
        expect(stage.shelfTicking.value, isTrue);
        expect(stage.ambient.running, isTrue);
      },
    );

    testWidgets(
      'keep the unified 3D view still while the sack opens over a product page',
      (tester) async {
        final stage = _stage();
        addTearDown(stage.dispose);
        stage.play(const ProductOpen('digger', colourway: 0, size: 0));
        stage.product.routeTo(1);
        expect(stage.shelfTicking.value, isTrue);
        expect(stage.product.anchor.visible, isTrue);
        // The turntable draws in the unified scene while the shelf's sway, lights and idle hold.
        expect(stage.ambient.running, isFalse);

        stage.play(const SackOpen(overProduct: true));
        expect(stage.shelfTicking.value, isFalse);
        expect(stage.ambient.running, isFalse);
        stage.activeSack!.routeTo(1);
        stage.activeSack!.routeTo(0.7);
        expect(stage.shelfTicking.value, isFalse);

        stage.activeSack!.gone();
        expect(stage.shelfTicking.value, isTrue);
        expect(stage.product.anchor.visible, isTrue);
        expect(stage.ambient.running, isFalse);
      },
    );

    testWidgets(
      'pause shelf sway, lights and toy idles while a product page opens, stays open and closes',
      (tester) async {
        final stage = _stage();
        addTearDown(stage.dispose);
        stage.play(const Opened(catalogue, reduced: false));
        expect(stage.ambient.running, isTrue);
        expect(stage.idleTimeOf('digger').running, isTrue);

        stage.play(const ProductOpen('digger', colourway: 0, size: 0));
        expect(stage.shelfTicking.value, isTrue);
        expect(stage.ambient.running, isFalse);
        expect(stage.idleTimeOf('digger').running, isFalse);

        for (final t in [0.3, 1.0, 0.5, 0.05]) {
          stage.product.routeTo(t);
          expect(stage.shelfTicking.value, isTrue, reason: 'at $t');
          expect(stage.ambient.running, isFalse, reason: 'at $t');
          expect(stage.idleTimeOf('digger').running, isFalse, reason: 'at $t');
        }

        stage.product.close();
        stage.product.routeTo(0);
        expect(stage.ambient.running, isFalse);

        stage.product.gone();
        expect(stage.shelfTicking.value, isTrue);
        expect(stage.ambient.running, isTrue);
        expect(stage.idleTimeOf('digger').running, isTrue);
      },
    );
  });

  group("the toys' idles", () {
    Map<String, bool> running(ShopStage stage) => {
      for (final toy in catalogue) toy.id: stage.idleTimeOf(toy.id).running,
    };

    testWidgets(
      'run for the toy at the front, and for the one that left it until it has faded out',
      (tester) async {
        final stage = _stage(testClock(tester));
        addTearDown(stage.dispose);
        // Before the shop opens no toy idles.
        expect(running(stage).values, everyElement(isFalse));

        stage.play(const Opened(catalogue, reduced: false));
        expect(running(stage), {
          'digger': true,
          'train': false,
          'top': false,
          'rings': false,
          'robot': false,
        });

        // The top comes to the front: the digger fades out of its idle on its own time.
        stage.play(Filtered(catalogue, was: catalogue, focus: 'top'));
        expect(stage.centreToy, 'top');
        expect(running(stage)['top'], isTrue);
        expect(running(stage)['digger'], isTrue);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 1000));
        expect(running(stage)['digger'], isTrue);
        await tester.pump(const Duration(milliseconds: 600));
        expect(running(stage), {
          'digger': false,
          'train': false,
          'top': true,
          'rings': false,
          'robot': false,
        });
      },
    );

    testWidgets('hold while no 3D view draws', (tester) async {
      final stage = _stage();
      addTearDown(stage.dispose);
      stage.play(const Opened(catalogue, reduced: false));
      expect(running(stage)['digger'], isTrue);

      stage.play(const SackOpen(overProduct: false));
      expect(running(stage).values, everyElement(isFalse));

      stage.activeSack!.gone();
      expect(running(stage)['digger'], isTrue);
    });
  });
}
