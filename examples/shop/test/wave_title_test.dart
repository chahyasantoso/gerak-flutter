import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:shop/app.dart';
import 'package:shop/src/ui/parts/wave_title.dart';

import 'support/shop_tests.dart';

Future<void> noGpu() async => throw StateError('no Flutter GPU in this test');

void main() {
  Future<void> open(WidgetTester tester, {bool? reduced}) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await loadSdkFonts(tester);
    await tester.pumpWidget(
      ShopApp(initialize: noGpu, reduced: reduced, clock: testClock(tester)),
    );
    await frames(tester, 1800);
  }

  testWidgets(
    "a swipe waves through the toys' names, and they rest as plain text",
    (tester) async {
      await open(tester);
      RenderWaveTitle title(String card) => tester.renderObject(
        find.descendant(
          of: find.byKey(ValueKey<String>('card $card')),
          matching: find.byType(WaveTitle),
        ),
      );
      expect(title('digger/0').resting, isTrue);
      expect(title('train/1').resting, isFalse);

      await tester.drag(
        find.byKey(const ValueKey<String>('toy carousel')),
        const Offset(-260, 0),
      );
      await frames(tester, 300);
      expect(title('train/1').resting, isFalse, reason: 'still on its way');
      await frames(tester, 1700);
      expect(title('train/1').resting, isTrue);
    },
  );

  testWidgets("with reduced motion the toys' names keep their weight", (
    tester,
  ) async {
    await open(tester, reduced: true);
    expect(find.byType(WaveTitle), findsNothing);
    expect(find.text('Dig-It Digger'), findsOneWidget);
  });
}
