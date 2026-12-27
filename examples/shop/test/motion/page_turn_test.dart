import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:provider/provider.dart';
import 'package:shop/app.dart';
import 'package:shop/src/motion/page_turn.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/ui/shop_page.dart';

import '../support/shop_tests.dart';

Future<void> _noGpu() async => throw StateError('no Flutter GPU in this test');

void main() {
  testWidgets('a toy page fades as one: its name as much as its other words', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadSdkFonts(tester);
    await tester.pumpWidget(
      ShopApp(initialize: _noGpu, night: false, clock: testClock(tester)),
    );
    await frames(tester, 1800);
    final carousel = find.byKey(const ValueKey<String>('toy carousel'));
    final stage = tester.element(find.byType(ShopPage)).read<ShopStage>();

    double strength(String words) =>
        tester.widget<Text>(find.text(words).first).style!.color!.a;
    final blurb = find.textContaining('A chunky digger');
    double blurbStrength() => tester.widget<Text>(blurb.first).style!.color!.a;
    final whole = blurbStrength();
    expect(strength('Dig-It Digger'), closeTo(1, 0.01));

    // Held a third of the way to the next toy: both words are as faint as their page.
    final finger = await tester.startGesture(tester.getCenter(carousel));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(-14, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final away = strength('Dig-It Digger');
    expect(away, inExclusiveRange(sidePageOpacity, 0.95));
    expect(away, closeTo(blurbStrength() / whole, 0.02));
    await finger.up();
    await frames(tester, 1200);
    expect(stage.product.busy, isFalse);
  });
}
