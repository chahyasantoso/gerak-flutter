import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:provider/provider.dart';
import 'package:shop/app.dart';
import 'package:shop/src/motion/checkout_stage.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/state/shop_controller.dart';
import 'package:shop/src/ui/shop_page.dart';

import 'support/shop_tests.dart';

Future<void> _noGpu() async => throw StateError('no Flutter GPU in this test');

Finder _key(String name) => find.byKey(ValueKey<String>(name));

const _screen = Size(390, 844);

/// Opens the sack over the shop front with [toys] in it, a line for each.
Future<({ShopController shop, ShopStage stage})> _openSack(
  WidgetTester tester, {
  List<String> toys = const ['digger', 'robot'],
  bool reduced = false,
}) async {
  tester.view
    ..physicalSize = _screen
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await loadSdkFonts(tester);
  final clock = testClock(tester);
  await tester.pumpWidget(
    ShopApp(initialize: _noGpu, night: true, clock: clock, reduced: reduced),
  );
  await frames(tester, 1800);
  final page = tester.element(find.byType(ShopPage));
  final shop = page.read<ShopController>();
  for (final toy in toys) {
    shop.openProduct(toy);
    await frames(tester, 100);
    shop.addToBag();
    shop.closeProduct();
    await frames(tester, 1200);
  }
  await tester.tap(_key('sack button'));
  await frames(tester, 1000);
  return (shop: shop, stage: page.read<ShopStage>());
}

/// Drags from [at] by [by] over 20 frames, then holds still, so it lets go with no speed.
Future<TestGesture> _pull(WidgetTester tester, Offset at, Offset by) async {
  final finger = await tester.startGesture(at);
  for (var i = 0; i < 20; i++) {
    await finger.moveBy(by / 20);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 200));
  return finger;
}

void main() {
  for (final reduced in [false, true]) {
    final how = reduced ? ', with reduced motion' : '';

    testWidgets('it is as big as the checkout, whatever is in it$how', (
      tester,
    ) async {
      final (:shop, stage: _) = await _openSack(tester, reduced: reduced);
      final checkout = checkoutLayout(_screen, EdgeInsets.zero);
      final page = Rect.fromLTRB(
        0,
        checkout.sheetTop,
        _screen.width,
        _screen.height,
      );
      expect(tester.getRect(_key('sack sheet')), page);

      shop
        ..removeLine('digger/0/0')
        ..removeLine('robot/0/0');
      await frames(tester, 1000);
      expect(tester.getRect(_key('sack sheet')), page);
      expect(tester.takeException(), isNull);
    });

    testWidgets('its back button and a tap on the page below close it$how', (
      tester,
    ) async {
      final (:shop, :stage) = await _openSack(tester, reduced: reduced);
      // A tap on the page itself does not.
      await tester.tapAt(_screen.center(Offset.zero) + const Offset(0, 120));
      await frames(tester, 100);
      expect(shop.state.sack, isTrue);

      await tester.tap(_key('sack back'));
      await frames(tester, 900);
      expect(shop.state.sack, isFalse);
      expect(stage.activeSack, isNull);
      expect(find.text('Your sack'), findsNothing);

      await tester.tap(_key('sack button'));
      await frames(tester, 1000);
      await tester.tapAt(const Offset(200, 20));
      await frames(tester, 900);
      expect(shop.state.sack, isFalse);
    });
  }

  testWidgets('it slides in from the right and out again', (tester) async {
    final (:shop, stage: _) = await _openSack(tester);
    double left() => tester.getTopLeft(_key('sack sheet')).dx;
    expect(left(), 0);
    shop.closeSack();
    await frames(tester, 200);
    expect(left(), greaterThan(20));
    expect(tester.getTopLeft(_key('sack sheet')).dy, 64);
    await frames(tester, 700);

    await tester.tap(_key('sack button'));
    var last = _screen.width + 1;
    for (var i = 0; i < 12; i++) {
      await frames(tester, 32);
      if (_key('sack sheet').evaluate().isEmpty) continue;
      expect(left(), lessThanOrEqualTo(last));
      last = left();
    }
    expect(last, lessThan(20));
  });

  testWidgets(
    'a swipe from the left edge closes it, and a pull down does not',
    (tester) async {
      final (:shop, stage: _) = await _openSack(tester);
      final down = await _pull(
        tester,
        Offset(_screen.width / 2, 80),
        const Offset(0, 320),
      );
      await down.up();
      await frames(tester, 900);
      expect(shop.state.sack, isTrue);
      expect(tester.getTopLeft(_key('sack sheet')), const Offset(0, 64));

      final aside = await _pull(
        tester,
        const Offset(4, 500),
        const Offset(300, 0),
      );
      await aside.up();
      await frames(tester, 900);
      expect(shop.state.sack, isFalse);
    },
  );

  testWidgets('a full sack scrolls between its header and its subtotal', (
    tester,
  ) async {
    final (:shop, stage: _) = await _openSack(
      tester,
      toys: const ['digger', 'robot', 'train', 'rings', 'top'],
    );
    final before = tester.getTopLeft(_key('line digger/0/0')).dy;
    final up = await _pull(
      tester,
      tester.getCenter(_key('sack list')),
      const Offset(0, -150),
    );
    await up.up();
    await frames(tester, 500);
    expect(
      tester.getTopLeft(_key('line digger/0/0')).dy,
      lessThan(before - 20),
    );
    expect(
      tester.getBottomLeft(_key('line top/0/0')).dy,
      lessThanOrEqualTo(tester.getTopLeft(_key('subtotal')).dy),
    );
    expect(shop.state.sack, isTrue);
  });

  testWidgets('a line is swiped out, and Undo puts it back in its place', (
    tester,
  ) async {
    final (:shop, stage: _) = await _openSack(tester);

    // Short: it springs back.
    final line = tester.getCenter(_key('line digger/0/0'));
    final short = await _pull(tester, line, const Offset(-70, 0));
    await short.up();
    await frames(tester, 600);
    expect(shop.state.cart.lines, hasLength(2));
    expect(_key('undo'), findsNothing);

    final far = await _pull(tester, line, const Offset(-190, 0));
    await far.up();
    await frames(tester, 900);
    expect(shop.state.cart.lines.single.toyId, 'robot');
    expect(_key('line digger/0/0'), findsNothing);

    await tester.tap(_key('undo'));
    await frames(tester, 900);
    expect(shop.state.cart.lines.map((l) => l.toyId), ['digger', 'robot']);
    expect(_key('undo'), findsNothing);
    expect(
      tester.getTopLeft(_key('line digger/0/0')).dy,
      lessThan(tester.getTopLeft(_key('line robot/0/0')).dy),
    );
    expect(tester.getTopLeft(_key('line digger/0/0')).dx, closeTo(16, 0.5));
  });

  testWidgets('an empty sack has no total nor checkout, but can be undone', (
    tester,
  ) async {
    final (:shop, stage: _) = await _openSack(tester, toys: const ['digger']);
    await tester.tap(_key('remove digger/0/0'));
    // The last line still flies off as the empty sack's words come in.
    await frames(tester, 100);
    expect(_key('line digger/0/0'), findsOneWidget);
    await frames(tester, 900);
    expect(find.text('Your sack is empty'), findsOneWidget);
    expect(_key('checkout'), findsNothing);
    expect(_key('subtotal'), findsNothing);
    expect(find.text('Rp0'), findsNothing);

    await tester.tap(_key('undo'));
    await frames(tester, 900);
    expect(shop.state.cart.count, 1);
    expect(find.text('Your sack is empty'), findsNothing);
    expect(_key('checkout'), findsOneWidget);
  });

  testWidgets('its buttons are big enough for a finger', (tester) async {
    await _openSack(tester, toys: const ['digger']);
    for (final name in ['fewer digger/0/0', 'more digger/0/0', 'sack back']) {
      final size = tester.getSize(_key(name));
      expect(size.width, greaterThanOrEqualTo(48), reason: name);
      expect(size.height, greaterThanOrEqualTo(48), reason: name);
    }
    expect(tester.getSize(_key('remove digger/0/0')).width, 48);
  });
}
