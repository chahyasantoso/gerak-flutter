// Flies a present into the sack on the 3D turntable through Flutter GPU: run with
// `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu`. Without it, it skips.
@Tags(['gpu'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart' show loadSdkFonts;
import 'package:provider/provider.dart';
import 'package:shop/src/motion/present_flight.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/state/shop_controller.dart';
import 'package:shop/src/ui/shop_page.dart';

import '../support/shop_tests.dart';

void main() {
  final noGpu = setUpGpu();
  testWidgets('the sack counts a present as it lands, one present at a time', (
    tester,
  ) async {
    if (noGpu() case final missing?) {
      return markTestSkipped('needs Flutter GPU: $missing');
    }
    insets(tester, 47, 34);
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    final models = await diskModels(tester);
    // The shop's own fonts, as on a phone: the test font draws every letter as wide as it is tall.
    await loadSdkFonts(tester);
    await tester.pumpWidget(
      shopWithShelf(models, night: true, clock: testClock(tester)),
    );
    await frames(tester, 1800);
    final page = tester.element(find.byType(ShopPage));
    final stage = page.read<ShopStage>();
    final shop = page.read<ShopController>();
    Finder key(String name) => find.byKey(ValueKey<String>(name));

    await tester.tap(key('look closer digger'));
    await frames(tester, 1000);
    await tester.tap(key('add to sack'));
    await frames(tester, 300);
    expect(shop.state.cart.count, 1);
    expect(stage.present.flying, isTrue);
    expect(stage.sack.shown.value, 0, reason: 'not counted before it lands');
    expect(key('sack count'), findsNothing);

    // A second tap while the present flies counts at once; the toy in the air still doesn't.
    await tester.tap(key('add to sack'));
    await frames(tester, 100);
    expect(shop.state.cart.count, 2);
    expect(stage.sack.shown.value, 1);

    // It hops off the turntable and flies over the page.
    await frames(tester, presentHopMs + 100 - 400);
    expect(stage.present.flight.value, isNotNull);
    expect(stage.sack.shown.value, 1);

    // It lands, on the first tap's time: the sack counts it too.
    await frames(tester, presentInSackMs - presentHopMs + 100);
    expect(stage.present.flying, isFalse);
    expect(stage.present.flight.value, isNull);
    expect(stage.sack.shown.value, 2);
    expect(key('sack count'), findsWidgets);
  });
}
