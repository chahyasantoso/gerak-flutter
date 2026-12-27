import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:provider/provider.dart';
import 'package:shop/app.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/ui/shop_page.dart';

import 'support/shop_tests.dart';

Future<void> _noGpu() async => throw StateError('no Flutter GPU in this test');

void main() {
  testWidgets('the sack stays in one place as a toy opens and closes', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    insets(tester, 47, 34);
    await loadSdkFonts(tester);
    Finder key(String name) => find.byKey(ValueKey<String>(name));
    await tester.pumpWidget(
      ShopApp(initialize: _noGpu, night: false, clock: testClock(tester)),
    );
    await frames(tester, 1800);
    final stage = tester.element(find.byType(ShopPage)).read<ShopStage>();
    final frontSack = stage.product.frontSack;
    final place = tester.getRect(key('sack button'));
    expect(frontSack.opacity, 1);

    await tester.tap(key('card digger/0'));
    for (var ms = 0; ms < 1000; ms += 50) {
      await frames(tester, 50);
      expect(tester.getRect(key('product sack')), place, reason: '$ms ms in');
      expect(frontSack.opacity, 0, reason: 'one sack shows, $ms ms in');
    }

    await tester.tap(key('product back'));
    await frames(tester, 1200);
    expect(key('product sack'), findsNothing);
    expect(tester.getRect(key('sack button')), place);
    expect(frontSack.opacity, 1);
  });
}
