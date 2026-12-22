import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:provider/provider.dart';
import 'package:shop/app.dart';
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

double _top(WidgetTester tester) => tester.getTopLeft(_key('sack sheet')).dy;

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

    testWidgets('the sheet is as tall as what is in it$how', (tester) async {
      final (:shop, stage: _) = await _openSack(tester, reduced: reduced);
      final two = _top(tester);
      expect(two, greaterThan(_screen.height * 0.25));
      // Both lines show whole between the header and the footer.
      expect(
        tester.getBottomLeft(_key('line robot/0/0')).dy,
        lessThanOrEqualTo(tester.getTopLeft(_key('subtotal')).dy),
      );

      shop.removeLine('digger/0/0');
      await frames(tester, 1000);
      expect(_top(tester), greaterThan(two + 40));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'pulled down far enough it closes, and short it goes back$how',
      (tester) async {
        final (:shop, :stage) = await _openSack(tester, reduced: reduced);
        final top = _top(tester);
        final grip = Offset(_screen.width / 2, top + 12);

        final short = await _pull(tester, grip, const Offset(0, 80));
        expect(_top(tester), closeTo(top + 80, 20));
        await short.up();
        await frames(tester, 800);
        expect(shop.state.sack, isTrue);
        expect(_top(tester), closeTo(top, 0.5));

        final far = await _pull(tester, grip, const Offset(0, 320));
        await far.up();
        await frames(tester, 900);
        expect(shop.state.sack, isFalse);
        expect(stage.activeSack, isNull);
        expect(find.text('Your sack'), findsNothing);
      },
    );
  }

  testWidgets('a flick down closes it, by its header or its list', (
    tester,
  ) async {
    final (:shop, stage: _) = await _openSack(tester);
    await tester.flingFrom(
      Offset(_screen.width / 2, _top(tester) + 12),
      const Offset(0, 90),
      1500,
    );
    await frames(tester, 900);
    expect(shop.state.sack, isFalse);

    await tester.tap(_key('sack button'));
    await frames(tester, 1000);
    await tester.fling(
      _key('line digger/0/0'),
      const Offset(0, 90),
      1500,
      warnIfMissed: false,
    );
    await frames(tester, 900);
    expect(shop.state.sack, isFalse);
  });

  testWidgets('a full sack scrolls, and is pulled down only from its top', (
    tester,
  ) async {
    final (:shop, :stage) = await _openSack(
      tester,
      toys: const ['digger', 'robot', 'train', 'rings', 'top'],
    );
    final top = _top(tester);
    final list = tester.getCenter(_key('sack list'));
    final up = await _pull(tester, list, const Offset(0, -150));
    await up.up();
    await frames(tester, 500);
    expect(_top(tester), closeTo(top, 0.5));

    // Back down past the top: the list first, then the sheet; back up, the sheet first.
    final finger = await _pull(tester, list, const Offset(0, 300));
    expect(_top(tester), greaterThan(top + 60));
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(0, -15));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_top(tester), closeTo(top, 0.5));
    expect(stage.activeSack!.pulled, 0);
    await finger.up();
    await frames(tester, 500);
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
