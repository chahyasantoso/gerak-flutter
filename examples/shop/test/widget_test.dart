import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart' show TextField;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show SwapText;
import 'package:provider/provider.dart';
import 'package:shop/app.dart';
import 'package:shop/src/domain/catalogue.dart';
import 'package:shop/src/domain/checkout.dart';
import 'package:shop/src/motion/order_motion.dart';
import 'package:shop/src/motion/melt.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/state/shop_controller.dart';
import 'package:shop/src/ui/loading_page.dart';
import 'package:shop/src/ui/parts/card_preview.dart';
import 'package:shop/src/ui/shop_page.dart';

import 'support/shop_tests.dart';

// The shop without its 3D view. The tests that draw the shelf are in test/gpu.
void main() {
  group('without the 3D view', () {
    Future<void> noGpu() async =>
        throw StateError('no Flutter GPU in this test');

    for (final phone in phones) {
      testWidgets('the shop front draws nothing out of place, ${phone.name}', (
        tester,
      ) async {
        final report = await checkScene(
          tester,
          () => ShopApp(initialize: noGpu, night: true),
          browseWalk,
          size: phone.size,
          padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
          // The Santa hat is meant to sit on the sign's "T".
          allowOverlap: const {'hat'},
          sheet: sheetPath('shop-${phone.name}'),
        );
        expect(report.clean, isTrue, reason: '$report');
        expect(report.moved, greaterThan(8));
      });
    }

    for (final phone in phones) {
      testWidgets('the snowy day draws nothing out of place, ${phone.name}', (
        tester,
      ) async {
        final report = await checkScene(
          tester,
          () => ShopApp(initialize: noGpu, night: false),
          browseWalk,
          size: phone.size,
          padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
          allowOverlap: const {'hat'},
          sheet: sheetPath('shop-${phone.name}-day'),
        );
        expect(report.clean, isTrue, reason: '$report');
      });
    }

    for (final phone in phones) {
      testWidgets(
        'the product page draws nothing out of place, ${phone.name}',
        (tester) async {
          final report = await checkScene(
            tester,
            () => ShopApp(initialize: noGpu, night: phone.name != 'large'),
            productWalk,
            size: phone.size,
            padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
            allowOverlap: const {'hat', ...productOverlap},
            sheet: sheetPath('product-${phone.name}'),
          );
          expect(report.errors, isEmpty, reason: '$report');
          expect(report.clean, isTrue, reason: '$report');
        },
      );
    }

    testWidgets('with reduced motion the product page only fades', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => ShopApp(initialize: noGpu, night: true, reduced: true),
        productWalk,
        size: const Size(390, 844),
        padding: const EdgeInsets.only(top: 47, bottom: 34),
        allowOverlap: const {'hat', ...productOverlap},
        sheet: sheetPath('product-calm'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });

    for (final phone in phones) {
      testWidgets('the sack draws nothing out of place, ${phone.name}', (
        tester,
      ) async {
        final report = await checkScene(
          tester,
          () => ShopApp(initialize: noGpu, night: phone.name != 'large'),
          sackWalk,
          size: phone.size,
          padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
          allowOverlap: const {'hat', ...sackOverlap},
          sheet: sheetPath('sack-${phone.name}'),
        );
        expect(report.errors, isEmpty, reason: '$report');
        expect(report.clean, isTrue, reason: '$report');
      });
    }

    testWidgets('with reduced motion the sack only fades', (tester) async {
      final report = await checkScene(
        tester,
        () => ShopApp(initialize: noGpu, night: true, reduced: true),
        sackWalk,
        size: const Size(390, 844),
        padding: const EdgeInsets.only(top: 47, bottom: 34),
        // With reduced motion the old count fades out where the new one fades in.
        allowOverlap: const {'hat', 'sack count *', ...sackOverlap},
        sheet: sheetPath('sack-calm'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });

    for (final phone in phones) {
      testWidgets('the checkout draws nothing out of place, ${phone.name}', (
        tester,
      ) async {
        final report = await checkScene(
          tester,
          () => ShopApp(initialize: noGpu, night: phone.name != 'large'),
          checkoutWalk,
          size: phone.size,
          padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
          allowOverlap: const {'hat', ...checkoutOverlap},
          sheet: sheetPath('checkout-${phone.name}'),
        );
        expect(report.errors, isEmpty, reason: '$report');
        expect(report.clean, isTrue, reason: '$report');
      });

      testWidgets('the payment draws nothing out of place, ${phone.name}', (
        tester,
      ) async {
        final report = await checkScene(
          tester,
          () => ShopApp(
            initialize: noGpu,
            night: phone.name == 'large',
            form: filledForm,
          ),
          checkoutPayWalk,
          size: phone.size,
          padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
          allowOverlap: const {'hat', ...checkoutOverlap},
          sheet: sheetPath('payment-${phone.name}'),
        );
        expect(report.errors, isEmpty, reason: '$report');
        expect(report.clean, isTrue, reason: '$report');
      });
    }

    for (final (phone, night) in [(phones[0], false), (phones[1], true)]) {
      testWidgets('when the 3D view cannot start the loading page fades and the shop says why, '
          '${phone.name}', (tester) async {
        final report = await checkScene(
          tester,
          () => ShopApp(
            initialize: () async {},
            night: night,
            loading: true,
            models: (loadedOne) async {
              for (var i = 0; i < 3; i++) {
                await Future<void>.delayed(const Duration(milliseconds: 150));
                loadedOne();
              }
              throw StateError('no Flutter GPU in this test');
            },
          ),
          loadingFailedWalk,
          size: phone.size,
          padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
          allowOverlap: {'hat', ...loadingOverlap},
          // The hat wobbles for as long as the shop shows.
          idle: const {'hat'},
          sheet: sheetPath('loading-failed-${phone.name}'),
        );
        expect(report.errors, isEmpty, reason: '$report');
        expect(report.clean, isTrue, reason: '$report');
      });
    }

    testWidgets(
      'the loading page covers the shop until the 3D view fails, then goes',
      (tester) async {
        await tester.pumpWidget(
          ShopApp(
            initialize: noGpu,
            night: true,
            loading: true,
            clock: testClock(tester),
          ),
        );
        expect(find.byType(LoadingPage), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(LoadingPage), findsNothing);
        expect(find.textContaining('could not start'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
      },
    );

    for (final phone in phones) {
      testWidgets(
        'paying with QRIS draws nothing out of place, ${phone.name}',
        (tester) async {
          final report = await checkScene(
            tester,
            () => ShopApp(
              initialize: noGpu,
              night: phone.name != 'phone',
              form: qrisForm,
            ),
            qrisWalk,
            size: phone.size,
            padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
            allowOverlap: {'hat', ...orderOverlap},
            sheet: sheetPath('qris-${phone.name}'),
          );
          expect(report.errors, isEmpty, reason: '$report');
          expect(report.clean, isTrue, reason: '$report');
        },
      );
    }

    testWidgets('with reduced motion paying with QRIS only fades', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => ShopApp(
          initialize: noGpu,
          night: true,
          reduced: true,
          form: qrisForm,
        ),
        qrisWalk,
        size: const Size(390, 844),
        padding: const EdgeInsets.only(top: 47, bottom: 34),
        allowOverlap: {'hat', ...orderOverlap},
        sheet: sheetPath('qris-calm'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });

    testWidgets('with reduced motion the checkout only fades', (tester) async {
      final report = await checkScene(
        tester,
        () => ShopApp(initialize: noGpu, night: true, reduced: true),
        checkoutWalk,
        size: const Size(390, 844),
        padding: const EdgeInsets.only(top: 47, bottom: 34),
        allowOverlap: const {'hat', ...checkoutOverlap},
        sheet: sheetPath('checkout-calm'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });

    testWidgets('with reduced motion the payment only fades', (tester) async {
      final report = await checkScene(
        tester,
        () => ShopApp(
          initialize: noGpu,
          night: false,
          reduced: true,
          form: filledForm,
        ),
        checkoutPayWalk,
        size: const Size(390, 844),
        padding: const EdgeInsets.only(top: 47, bottom: 34),
        allowOverlap: const {'hat', ...checkoutOverlap},
        sheet: sheetPath('payment-calm'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });

    for (final phone in phones) {
      testWidgets('the order page draws nothing out of place, ${phone.name}', (
        tester,
      ) async {
        final report = await checkScene(
          tester,
          () => ShopApp(
            initialize: noGpu,
            night: phone.name != 'large',
            form: orderForm,
          ),
          orderWalk,
          size: phone.size,
          padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
          allowOverlap: {'hat', ...orderOverlap},
          sheet: sheetPath('order-${phone.name}'),
        );
        expect(report.errors, isEmpty, reason: '$report');
        expect(report.clean, isTrue, reason: '$report');
      });
    }

    for (final phone in phones) {
      testWidgets(
        'a whole shopping trip draws nothing out of place, ${phone.name}',
        (tester) async {
          final report = await checkScene(
            tester,
            () => ShopApp(
              initialize: noGpu,
              night: phone.name != 'large',
              form: orderForm,
            ),
            tripWalk,
            size: phone.size,
            padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
            allowOverlap: tripOverlap,
            sheet: sheetPath('trip-${phone.name}'),
          );
          expect(report.errors, isEmpty, reason: '$report');
          expect(report.clean, isTrue, reason: '$report');
          expect(report.moved, greaterThan(40));
        },
      );
    }

    testWidgets('with reduced motion a whole shopping trip only fades', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => ShopApp(
          initialize: noGpu,
          night: true,
          reduced: true,
          form: orderForm,
        ),
        tripWalk,
        size: const Size(390, 844),
        padding: const EdgeInsets.only(top: 47, bottom: 34),
        allowOverlap: tripOverlap,
        sheet: sheetPath('trip-calm'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });

    testWidgets('a whole shopping trip renders the same frames twice', (
      tester,
    ) async {
      await expectTripReel(
        tester,
        () => ShopApp(initialize: noGpu, night: true, form: orderForm),
        name: 'trip',
        phone: phones[1],
        fps: reelAsked ? 30 : 10,
      );
    });

    testWidgets('with reduced motion the order page only fades', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => ShopApp(
          initialize: noGpu,
          night: true,
          reduced: true,
          form: orderForm,
        ),
        orderWalk,
        size: const Size(390, 844),
        padding: const EdgeInsets.only(top: 47, bottom: 34),
        allowOverlap: {'hat', ...orderOverlap},
        sheet: sheetPath('order-calm'),
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.clean, isTrue, reason: '$report');
    });

    for (final phone in phones) {
      testWidgets('no problem line is cut off, ${phone.name}', (tester) async {
        insets(tester, phone.top, phone.bottom);
        tester.view
          ..physicalSize = phone.size
          ..devicePixelRatio = 1;
        // Real letters: the test font's are wider than Roboto's.
        await loadSdkFonts(tester);
        Finder key(String name) => find.byKey(ValueKey<String>(name));

        // Opens the checkout with [form] filled in, and Next shows the step's problems.
        Future<ShopController> checkout(CheckoutForm form) async {
          await tester.pumpWidget(
            ShopApp(
              key: UniqueKey(),
              initialize: noGpu,
              night: true,
              clock: testClock(tester),
              form: form,
            ),
          );
          await frames(tester, 1800);
          final shop = tester
              .element(find.byType(ShopPage))
              .read<ShopController>();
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
          if (shop.state.checkout?.step == CheckoutStep.payment) {
            await tester.tap(key('next'));
            await frames(tester, 800);
          }
          return shop;
        }

        // The problem lines that do not fit, of those on the step. (A hint in an empty field that
        // is not showing reads as cut too, so only problems count.)
        List<String> cut(ShopController shop) => [
          for (final paragraph in tester.renderObjectList<RenderParagraph>(
            find.descendant(
              of: find.byType(TextField),
              matching: find.byType(RichText),
            ),
          ))
            if (paragraph.didExceedMaxLines &&
                shop.state.checkout!.problems.containsValue(
                  paragraph.text.toPlainText(),
                ))
              paragraph.text.toPlainText(),
        ];

        // Every field empty.
        var shop = await checkout(const CheckoutForm());
        expect(find.text('Enter your postcode'), findsOneWidget);
        final seen = <String>{...cut(shop)};

        // The longer messages of the half-width fields.
        shop = await checkout(
          CheckoutForm(
            values: {
              for (final field in [Field.name, Field.address, Field.town])
                field: 'x',
              Field.postcode: '#',
            },
          ),
        );
        expect(find.text('Use letters and digits'), findsOneWidget);
        seen.addAll(cut(shop));

        shop = await checkout(
          CheckoutForm(
            values: {...orderForm.values, Field.expiry: '', Field.cvv: ''},
          ),
        );
        expect(shop.state.checkout?.step, CheckoutStep.payment);
        expect(find.text('Enter the expiry date'), findsOneWidget);
        seen.addAll(cut(shop));

        shop = await checkout(
          CheckoutForm(
            values: {
              ...orderForm.values,
              Field.expiry: '12/20',
              Field.cvv: '1',
            },
          ),
        );
        expect(find.text('This card has expired'), findsOneWidget);
        expect(find.text('Enter 3 digits'), findsOneWidget);
        seen.addAll(cut(shop));
        expect(seen, isEmpty);
      });
    }

    testWidgets(
      'the order page: the letters, number and sleigh come in, and Back to the shop empties the sack',
      (tester) async {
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
        await frames(tester, placingMs + 100);
        final number = shop.state.checkout?.order;
        expect(number, matches(RegExp(r'^TB-')));
        expect(find.text('Back to the shop'), findsWidgets);

        // Each letter drops from above and lands, then the number rolls in.
        final checkoutStage = stage.activeCheckout!;
        final first = checkoutStage.order.title.pieces.first.node;
        expect(first.pose['y'], lessThan(0));
        await frames(tester, 2000);
        expect(
          checkoutStage.orderThings.painted,
          contains(checkoutStage.order.sleigh),
        );
        await frames(tester, 1500);
        expect(first.pose['y'], closeTo(0, 0.5));
        final digits = checkoutStage.order.number!.pieces;
        expect(digits, hasLength(orderNumberLength));
        expect(digits.last.node.pose['y'], closeTo(0, 0.5));

        await tester.tap(key('back to the shop'));
        await frames(tester, 1400);
        expect(shop.state.checkout, isNull);
        expect(shop.state.sack, isFalse);
        expect(shop.state.cart.isEmpty, isTrue);
        expect(find.text('Back to the shop'), findsNothing);
        expect(stage.activeCheckout, isNull);
        expect(checkoutStage.disposed, isTrue);
        // The top bar's sack button counts none again.
        expect(stage.sack.shown.value, 0);
        expect(find.bySemanticsLabel('Sack, empty'), findsWidgets);
      },
    );

    testWidgets(
      'closing the checkout, its total rides out with the sheet instead of over the fields',
      (tester) async {
        insets(tester, 47, 34);
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1;
        await tester.pumpWidget(
          ShopApp(
            initialize: noGpu,
            night: true,
            clock: testClock(tester),
            form: orderForm,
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
        expect(stage.activeCheckout!.route, closeTo(1, 0.001));

        await tester.tap(key('checkout back'));
        var seen = 0;
        for (var t = 0.0; t < 900; t += 1000 / 60) {
          await tester.pump(const Duration(microseconds: 16667));
          final active = stage.activeCheckout;
          if (active == null || !active.busy || active.route <= 0) break;
          final total = active.total.pose;
          final sheet = active.sheet.pose;
          expect(
            total['y'] ?? 0.0,
            closeTo(0, 0.01),
            reason: 'at ${active.route}',
          );
          expect(
            total['x'] ?? 0.0,
            closeTo(sheet['x'] ?? 0.0, 0.5),
            reason: 'at ${active.route}',
          );
          seen++;
        }
        expect(seen, greaterThan(5));
        await frames(tester, 600);
        expect(shop.state.checkout, isNull);
        expect(stage.activeCheckout, isNull);

        // Opened again, it arcs up from the sack's subtotal as before.
        await tester.tap(key('checkout'));
        var lowest = 0.0;
        for (var t = 0.0; t < 800; t += 1000 / 60) {
          await tester.pump(const Duration(microseconds: 16667));
          final active = stage.activeCheckout;
          if (active != null) {
            lowest = math.max(lowest, active.total.pose['y'] ?? 0.0);
          }
        }
        expect(lowest, greaterThan(100));
        expect(stage.activeCheckout!.total.pose['y'] ?? 0.0, closeTo(0, 0.5));
      },
    );

    testWidgets(
      'the checkout: a step with problems stops it, the card turns for its CVV, and the order goes through',
      (tester) async {
        insets(tester, 47, 34);
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1;
        final clock = testClock(tester);
        await tester.pumpWidget(
          ShopApp(initialize: noGpu, night: true, clock: clock),
        );
        await frames(tester, 1800);
        final page = tester.element(find.byType(ShopPage));
        final shop = page.read<ShopController>();
        final stage = page.read<ShopStage>();
        Finder key(String name) => find.byKey(ValueKey<String>(name));
        // Scrolls step [list]'s page until [name] is on it.
        Future<void> reveal(String name, String list) async {
          await tester.scrollUntilVisible(
            key(name),
            150,
            scrollable: find
                .descendant(
                  of: find.byKey(PageStorageKey<String>(list)),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await frames(tester, 100);
        }

        Future<void> type(Field field, String text) async {
          await tester.ensureVisible(key('field ${field.name}'));
          await tester.enterText(key('field ${field.name}'), text);
          await frames(tester, 100);
        }

        await tester.tap(key('look closer digger'));
        await frames(tester, 1000);
        await tester.tap(key('add to sack'));
        await frames(tester, 600);
        await tester.tap(key('product sack'));
        await frames(tester, 900);
        await tester.tap(key('checkout'));
        await frames(tester, 800);
        expect(shop.state.checkout?.step, CheckoutStep.delivery);
        expect(find.text('Checkout'), findsWidgets);

        // Next with nothing filled in: the step stays, and says what is missing.
        await tester.tap(key('next'));
        await frames(tester, 700);
        expect(shop.state.checkout?.step, CheckoutStep.delivery);
        expect(find.text('Enter your name'), findsOneWidget);
        await type(Field.name, 'Ada');
        expect(find.text('Enter your name'), findsNothing);
        await type(Field.address, '1 Snowdrift Lane');
        await type(Field.town, 'Frostbury');
        await type(Field.postcode, 'FB1 2XM');

        // Gift wrap brings its note; the reindeer travel free.
        await reveal('gift wrap', 'delivery');
        await tester.tap(key('gift wrap'));
        await frames(tester, 600);
        expect(shop.state.checkout?.form.giftWrap, isTrue);
        expect(key('field giftNote'), findsOneWidget);
        await reveal('delivery reindeer', 'delivery');
        await tester.tap(key('delivery reindeer'));
        await frames(tester, 600);
        final digger = toyById('digger').priceFor(0);
        expect(
          find.bySemanticsLabel(formatPrice(digger + giftWrapPrice)),
          findsWidgets,
        );

        await tester.tap(key('next'));
        await frames(tester, 700);
        expect(shop.state.checkout?.step, CheckoutStep.payment);
        expect(stage.activeCheckout!.pages.page, closeTo(1, 0.01));

        // The card turns over while its CVV is typed.
        await tester.tap(key('field cvv'));
        await frames(tester, 900);
        expect(stage.activeCheckout!.front.pose['rotateY'], closeTo(180, 2));
        await type(Field.cvv, '123');
        await type(Field.cardNumber, '4242424242424242');
        expect(find.text('4242 4242 4242 4242'), findsWidgets);
        await frames(tester, 900);
        expect(stage.activeCheckout!.front.pose['rotateY'], closeTo(0, 2));
        await type(Field.expiry, '1240');
        expect(find.text('12/40'), findsWidgets);
        await type(Field.cardName, 'Ada Snow');

        // Swiped on to the review.
        // From the card: on a text field a sideways drag moves the cursor instead.
        await tester.drag(find.byType(CardPreview), const Offset(-300, 0));
        await frames(tester, 900);
        expect(shop.state.checkout?.step, CheckoutStep.review);
        expect(find.textContaining('Card ending 4242'), findsOneWidget);

        // Back is a step back; the step bar goes forward again.
        expect(await tester.binding.handlePopRoute(), isTrue);
        await frames(tester, 700);
        expect(shop.state.checkout?.step, CheckoutStep.payment);
        await tester.tap(key('step review'));
        await frames(tester, 700);
        expect(shop.state.checkout?.step, CheckoutStep.review);

        // Placing waits a moment, then the order has its number.
        await tester.tap(key('place order'));
        await frames(tester, 300);
        expect(shop.state.checkout?.placing, isTrue);
        expect(find.text('Wrapping your toys…'), findsOneWidget);
        await frames(tester, placingMs.toDouble());
        expect(shop.state.checkout?.order, matches(RegExp(r'^TB-')));

        // Back on the order goes back to the shop, with an empty sack.
        expect(await tester.binding.handlePopRoute(), isTrue);
        await frames(tester, 1200);
        expect(shop.state.checkout, isNull);
        expect(shop.state.sack, isFalse);
        expect(shop.state.cart.isEmpty, isTrue);
      },
    );

    testWidgets(
      'the sack: it counts, steps, throws a line out, empties, and back closes it first',
      (tester) async {
        insets(tester, 47, 34);
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1;
        final clock = testClock(tester);
        await tester.pumpWidget(
          ShopApp(initialize: noGpu, night: true, clock: clock),
        );
        await frames(tester, 1800);
        final shop = tester
            .element(find.byType(ShopPage))
            .read<ShopController>();
        Finder key(String name) => find.byKey(ValueKey<String>(name));
        String badge() => tester
            .widgetList<Text>(
              find.descendant(
                of: key('sack count'),
                matching: find.byType(Text),
              ),
            )
            .map((text) => text.data)
            .join();

        // Nothing in it: no badge. Two diggers go in, a small and a large.
        expect(key('sack count'), findsNothing);
        await tester.tap(key('look closer digger'));
        await frames(tester, 1000);
        await tester.tap(key('add to sack'));
        await tester.tap(key('size 1'));
        await frames(tester, 600);
        await tester.tap(key('add to sack'));
        await frames(tester, 600);
        expect(shop.state.cart.count, 2);
        expect(badge(), contains('2'));

        // Over the product page the sack opens, and back closes the sack first, then the page.
        await tester.tap(key('product sack'));
        await frames(tester, 900);
        expect(shop.state.sack, isTrue);
        expect(find.text('Your sack'), findsOneWidget);
        expect(await tester.binding.handlePopRoute(), isTrue);
        await frames(tester, 800);
        expect(shop.state.sack, isFalse);
        expect(shop.state.open, 'digger');
        expect(find.text('Your sack'), findsNothing);
        expect(await tester.binding.handlePopRoute(), isTrue);
        await frames(tester, 900);
        expect(shop.state.open, isNull);

        // From the top bar: the lines, each priced, and the subtotal.
        await tester.tap(key('sack button'));
        await frames(tester, 900);
        final small = toyById('digger').priceFor(0);
        final large = toyById('digger').priceFor(1);
        expect(key('line digger/0/0'), findsOneWidget);
        expect(key('line digger/0/1'), findsOneWidget);
        expect(
          tester.widget<SwapText>(key('sack toys')).text,
          '2 toys for Christmas',
        );
        expect(
          find.bySemanticsLabel(formatPrice(small + large)),
          findsOneWidget,
        );

        // One more small one: its line, the subtotal and the badge count it. The subtotal grows a
        // digit as it rolls, and its "Rp" stays one sign throughout.
        await tester.tap(key('more digger/0/0'));
        await tester.pump();
        expect(shownPrice(tester, key('subtotal')), formatPrice(small + large));
        await frames(tester, 120);
        final sign = find.descendant(
          of: key('subtotal'),
          matching: find.text('R'),
        );
        expect(sign, findsOneWidget);
        await frames(tester, 580);
        expect(sign, findsOneWidget);
        expect(shop.state.cart.lineOf('digger/0/0')!.quantity, 2);
        expect(
          find.bySemanticsLabel(formatPrice(small * 2 + large)),
          findsOneWidget,
        );
        expect(badge(), contains('3'));

        // Taken out, the small ones are thrown off the page and the large one slides up.
        final before = tester.getTopLeft(key('line digger/0/1')).dy;
        await tester.tap(key('remove digger/0/0'));
        await frames(tester, 900);
        expect(key('line digger/0/0'), findsNothing);
        expect(tester.getTopLeft(key('line digger/0/1')).dy, lessThan(before));
        expect(shop.state.cart.count, 1);

        // One fewer than one takes the last out: the sack is empty, and Find a toy closes it.
        await tester.tap(key('fewer digger/0/1'));
        await frames(tester, 900);
        expect(shop.state.cart.isEmpty, isTrue);
        expect(find.text('Your sack is empty'), findsOneWidget);
        expect(key('sack count'), findsNothing);
        await tester.tap(key('find a toy'));
        await frames(tester, 800);
        expect(shop.state.sack, isFalse);
        expect(find.text('Your sack'), findsNothing);
        // With nothing open, back is the system's.
        expect(await tester.binding.handlePopRoute(), isFalse);
      },
    );

    testWidgets(
      'the product page: choices, the sack, and back closes it, then the system',
      (tester) async {
        insets(tester, 47, 34);
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1;
        final clock = testClock(tester);
        await tester.pumpWidget(
          ShopApp(initialize: noGpu, night: true, clock: clock),
        );
        await frames(tester, 1800);
        final shop = tester
            .element(find.byType(ShopPage))
            .read<ShopController>();
        await tester.tap(
          find.byKey(const ValueKey<String>('look closer digger')),
        );
        await frames(tester, 900);
        expect(shop.state.open, 'digger');
        expect(find.text('Add to sack · Rp349.000'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey<String>('size 1')));
        await frames(tester, 600);
        expect(shop.state.sizeOf('digger'), 1);
        expect(find.text('Add to sack · Rp428.000'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey<String>('colour 2')));
        await frames(tester, 600);
        expect(shop.state.colourwayOf('digger'), 2);

        await tester.tap(find.byKey(const ValueKey<String>('add to sack')));
        await tester.tap(find.byKey(const ValueKey<String>('add to sack')));
        await frames(tester, 300);
        expect(shop.state.cart.count, 2);
        expect(find.byKey(const ValueKey<String>('sack count')), findsWidgets);

        // Android's back closes the page, and the shop keeps the sack.
        expect(await tester.binding.handlePopRoute(), isTrue);
        await frames(tester, 900);
        expect(shop.state.open, isNull);
        expect(
          find.byKey(const ValueKey<String>('product sheet')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('sack count')),
          findsOneWidget,
        );
        // The card shows the price of the size chosen, the price that flew back to it.
        expect(find.text('Rp428.000'), findsWidgets);
        // With no page open, back is the system's.
        expect(await tester.binding.handlePopRoute(), isFalse);

        // A back that comes while a page is still closing, as the phone's back gesture may right
        // after a swipe on the page's edge closed it, is the page's, not the system's.
        await tester.tap(
          find.byKey(const ValueKey<String>('look closer digger')),
        );
        await frames(tester, 900);
        await tester.tap(find.byKey(const ValueKey<String>('product back')));
        await frames(tester, 100);
        expect(shop.state.open, isNull);
        expect(await tester.binding.handlePopRoute(), isTrue);
        await frames(tester, 900);
        expect(await tester.binding.handlePopRoute(), isFalse);
        clock.stop();
      },
    );

    testWidgets(
      "Android's back gesture drags the page: let go short it stays, committed it closes",
      (tester) async {
        insets(tester, 47, 34);
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1
          // Gesture navigation keeps the screen's edges for the phone's own gestures.
          ..systemGestureInsets = const FakeViewPadding(left: 30, right: 30);
        // Whether back is the app's, as the app last told the phone.
        final appHasBack = <bool>[];
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
            appHasBack.add(call.arguments as bool);
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        // The phone's back gesture, as Android sends it with predictive back on.
        Future<void> gesture(String method, [double? progress]) =>
            messenger.handlePlatformMessage(
              'flutter/backgesture',
              const StandardMethodCodec().encodeMethodCall(
                MethodCall(
                  method,
                  progress == null
                      ? null
                      : <String, Object>{
                          'touchOffset': <double>[12, 500],
                          'progress': progress,
                          'swipeEdge': 0,
                        },
                ),
              ),
              (_) {},
            );

        final clock = testClock(tester);
        await tester.pumpWidget(
          ShopApp(initialize: noGpu, night: true, clock: clock),
        );
        await frames(tester, 1800);
        final page = tester.element(find.byType(ShopPage));
        final shop = page.read<ShopController>();
        final product = page.read<ShopStage>().product;
        expect(appHasBack, isNot(contains(true)));
        await tester.tap(
          find.byKey(const ValueKey<String>('look closer digger')),
        );
        await frames(tester, 900);
        expect(shop.state.open, 'digger');
        expect(appHasBack.last, isTrue);
        // The edge is the phone's: the page lays no strip of its own over it.
        expect(find.byKey(const ValueKey<String>('back edge')), findsNothing);

        // The page follows the finger; let go short and it springs open again.
        await gesture('startBackGesture', 0);
        await gesture('updateBackGestureProgress', 0.3);
        await frames(tester, 50);
        expect(product.route, closeTo(0.7, 0.01));
        await gesture('cancelBackGesture');
        await frames(tester, 900);
        expect(shop.state.open, 'digger');
        expect(product.route, 1);

        // Committed, it closes from where the finger left it. Back stays the app's until the
        // page has gone, so a quick second back does not leave the app.
        await gesture('startBackGesture', 0);
        await gesture('updateBackGestureProgress', 0.4);
        await frames(tester, 50);
        await gesture('commitBackGesture');
        await frames(tester, 100);
        expect(shop.state.open, isNull);
        expect(product.route, inExclusiveRange(0, 0.6));
        expect(appHasBack.last, isTrue);
        expect(await tester.binding.handlePopRoute(), isTrue);
        await frames(tester, 900);
        expect(product.route, 0);
        expect(appHasBack.last, isFalse);
        clock.stop();
      },
    );

    testWidgets('the look melts from night to day and back', (tester) async {
      final report = await checkScene(
        tester,
        () => ShopApp(initialize: noGpu, night: true),
        lookWalk,
        size: const Size(390, 844),
        padding: const EdgeInsets.only(top: 47, bottom: 34),
        allowOverlap: const {'hat'},
        sheet: sheetPath('shop-melt'),
      );
      expect(report.clean, isTrue, reason: '$report');
    });

    testWidgets(
      'the sun button melts the night into day, and waits until it has; a change mid-melt melts back',
      (tester) async {
        insets(tester, 47, 34);
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1;
        await tester.pumpWidget(
          ShopApp(initialize: noGpu, night: true, clock: testClock(tester)),
        );
        await frames(tester, 1800);
        final page = tester.element(find.byType(ShopPage));
        final stage = page.read<ShopStage>();
        final controller = page.read<ShopController>();
        expect(stage.night, isTrue);
        expect(stage.melt.painted, isEmpty, reason: 'opening melts nothing');
        expect(find.bySemanticsLabel('Switch to day'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('look button')));
        await frames(tester, 100);
        expect(controller.state.night, isFalse);
        expect(stage.night, isFalse);
        expect(find.bySemanticsLabel('Switch to night'), findsOneWidget);
        final first = stage.melt.painted.single;
        expect(first.size, const Size(390, 844));

        // Tapped again as it melts: nothing, not another picture of the screen.
        await frames(tester, 500);
        await tester.tap(find.byKey(const ValueKey('look button')));
        await frames(tester, 100);
        expect(stage.night, isFalse);
        expect(stage.melt.painted.single, same(first));

        // The phone's own setting still changes it: a new picture, with the first melt in it,
        // melts back.
        controller.phoneLook(night: true);
        await frames(tester, 100);
        expect(stage.night, isTrue);
        expect(
          stage.melt.painted.single,
          isNot(same(first)),
          reason: 'the new picture already shows the first, so its melt is cut short',
        );
        expect(first.picture.debugDisposed, isTrue);

        await frames(tester, meltMs + 100);
        expect(stage.melt.painted, isEmpty, reason: 'it has melted away');

        // And then the button takes a tap again.
        await tester.tap(find.byKey(const ValueKey('look button')));
        await frames(tester, 100);
        expect(stage.night, isFalse);
      },
    );

    testWidgets("the shop opens in the phone's look and follows it, melting", (
      tester,
    ) async {
      insets(tester, 47, 34);
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pumpWidget(
        ShopApp(initialize: noGpu, clock: testClock(tester)),
      );
      await frames(tester, 1800);
      final stage = tester.element(find.byType(ShopPage)).read<ShopStage>();
      expect(stage.night, isTrue, reason: 'the phone is dark');
      expect(stage.melt.painted, isEmpty);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await frames(tester, 100);
      expect(stage.night, isFalse, reason: 'the phone turned light');
      expect(stage.melt.painted, hasLength(1));
      await frames(tester, meltMs);
      expect(stage.melt.painted, isEmpty);
    });

    testWidgets('with reduced motion the old look only fades', (tester) async {
      insets(tester, 47, 34);
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      await tester.pumpWidget(
        ShopApp(
          initialize: noGpu,
          night: true,
          reduced: true,
          clock: testClock(tester),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final stage = tester.element(find.byType(ShopPage)).read<ShopStage>();
      await tester.tap(find.byKey(const ValueKey('look button')));
      await frames(tester, 100);
      expect(stage.night, isFalse);
      expect(stage.melt.painted, hasLength(1));
      await frames(tester, meltCalmMs);
      expect(stage.melt.painted, isEmpty, reason: 'a quick fade, not a melt');
    });

    testWidgets(
      'a card either side slides to the middle; only the middle one plays',
      (tester) async {
        insets(tester, 47, 34);
        tester.view
          ..physicalSize = const Size(390, 844)
          ..devicePixelRatio = 1;
        await tester.pumpWidget(ShopApp(initialize: noGpu));
        await tester.pump(const Duration(milliseconds: 1800));
        ShopController controller() =>
            tester.element(find.byType(ShopPage)).read<ShopController>();

        // The train's card peeks in at the right edge; tap what shows of it.
        final peek = tester.getRect(find.byKey(const ValueKey('card train/1')));
        await tester.tapAt(Offset(390 - 8, peek.center.dy));
        // The slide starts on the next frame.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 900));
        expect(
          controller().state.picked,
          isNull,
          reason: 'a side card does not play',
        );
        final middle = tester.getRect(
          find.byKey(const ValueKey('card train/1')),
        );
        expect(
          middle.center.dx,
          closeTo(195, 2),
          reason: 'it slid to the middle',
        );

        await tester.tap(find.byKey(const ValueKey('card train/1')));
        await tester.pump(const Duration(milliseconds: 600));
        expect(
          controller().state.picked,
          'train',
          reason: 'the middle card plays',
        );
      },
    );

    testWidgets('with reduced motion everything is in place at once', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => ShopApp(initialize: noGpu, reduced: true),
        SceneScript.parse('{"steps": [{"wait": 100}, {"frame": "still"}]}'),
        size: const Size(390, 844),
        padding: const EdgeInsets.only(top: 47, bottom: 34),
      );
      expect(report.clean, isTrue, reason: '$report');
      expect(report.moved, 0);
    });
  });
}
