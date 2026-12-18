import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shop/app.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/ui/shop_page.dart';
import 'package:shop/src/ui/toy_carousel.dart';

import 'support/shop_tests.dart';

Future<void> noGpu() async => throw StateError('no Flutter GPU in this test');

void main() {
  testWidgets(
    'a product page opened from a card off the first page closes back to that card, '
    'still in the middle and not faded',
    (tester) async {
      final prev = FlutterError.onError;
      FlutterError.onError = (d) { if ('${d.exception}'.contains('overflowed')) return; prev?.call(d); };
      addTearDown(() => FlutterError.onError = prev);
      tester.view
        ..physicalSize = const Size(412, 915)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Finder key(String name) => find.byKey(ValueKey<String>(name));

      await tester.pumpWidget(
        ShopApp(initialize: noGpu, night: true, clock: testClock(tester)),
      );
      await frames(tester, 1800);
      final stage = tester.element(find.byType(ShopPage)).read<ShopStage>();

      // Back past the first card: the Wind-up Robot comes to the middle.
      for (var i = 0; i < 4; i++) { await tester.drag(key('toy carousel'), const Offset(-260, 0)); await frames(tester, 1000); }
      final want = stage.centreToy!; final wantPage = stage.centre.value;
      // ignore: avoid_print
      print('CENTRE $want $wantPage');
      final before = tester.state(find.byType(ToyCarousel));
      final ts = <String>[];
      await tester.tap(key('look closer $want'));
      for (var i = 0; i < 60; i++) { await tester.pump(const Duration(milliseconds: 16)); ts.add('${stage.product.panel.transform != null}'); }
      await tester.tap(key('product back'));
      for (var i = 0; i < 60; i++) { await tester.pump(const Duration(milliseconds: 16)); ts.add('${stage.product.panel.transform != null}'); }
      await frames(tester, 1200);

      // The carousel kept its page: the robot's card is still the one in the middle.
      // ignore: avoid_print
      print('SAME STATE: ${identical(before, tester.state(find.byType(ToyCarousel)))} transforms: ${ts.toSet()} ${ts.join(",")}');
      expect(stage.product.busy, isFalse);
      // ignore: avoid_print
      print('AFTER ${stage.centreToy} ${stage.centre.value}');
      expect(stage.centreToy, want);
      expect(stage.centre.value, wantPage);
      final card = key('card $want/$wantPage');
      expect(card, findsOneWidget);
      expect(tester.getCenter(card).dx, closeTo(412 / 2, 12));

      // And its name shows in full ink, not faded as a card to the side.
      final title = tester.widget<Text>(
        find.descendant(of: card, matching: find.byType(Text).first),
      );
      expect(title.style?.color?.a, closeTo(1.0, 0.02));
    },
  );
}
