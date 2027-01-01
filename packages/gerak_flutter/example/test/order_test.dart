import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/theater.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:jar/demos.dart';
import 'package:jar/src/domain/order_state.dart';
import 'package:jar/src/motion/order_roles.dart';
import 'package:jar/src/ui/order_page.dart';

/// On, back and on again, each before the last change is over.
const _quickTaps = '''
{"steps": [
  {"frame": "start"},
  {"tap": {"text": "Next"}}, {"wait": 120},
  {"tap": {"text": "Next"}}, {"wait": 120},
  {"tap": {"text": "Back"}}, {"wait": 120},
  {"tap": {"text": "Next"}}, {"wait": 120},
  {"tap": {"text": "Next"}}, {"wait": 1200},
  {"frame": "end"}
]}
''';

void main() {
  test('everything finds its place, whatever comes after whatever', () {
    expect(
      checkStates(
        states: const [Packing(3), OnItsWay(0, 800), AtTheDoor(), Received()],
        roles: (_) => orderRoles,
      ),
      isEmpty,
    );
  });

  for (final calm in const [false, true]) {
    testWidgets('quick taps, ${calm ? 'reduced' : 'full'} motion', (
      tester,
    ) async {
      final report = await checkScene(
        tester,
        () => const OrderApp(),
        SceneScript.parse(_quickTaps),
        size: const Size(400, 700),
        calm: calm,
        checkRepaints: true,
      );
      expect(report.clean, isTrue, reason: '$report');
    });
  }

  testWidgets('the ring begins empty, however long the packing took', (
    tester,
  ) async {
    await tester.pumpWidget(const OrderApp());
    await tester.pump(const Duration(seconds: 30));
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final ring = tester.widget<Painted>(find.byType(Painted)).node;
    expect(ring.read('full'), closeTo(.1, .01));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('with animations removed all is in its place at once', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: OrderApp(),
      ),
    );
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 17));
    final nodes = [
      for (final moved in tester.widgetList<Moved>(find.byType(Moved)))
        moved.node,
    ];
    final parcel = nodes.singleWhere((node) => node.name == 'parcel');
    expect(parcel.read('x'), 0);
    expect(parcel.read('y'), -8);
    final receipt = nodes.singleWhere((node) => node.name == 'receipt');
    expect(receipt.read('y'), -58, reason: 'it only fades');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the tabs go from one demo to the other', (tester) async {
    await tester.pumpWidget(const DemosApp());
    expect(find.byType(OrderPage), findsNothing);
    await tester.tap(find.text('Order').first);
    await tester.pump();
    expect(find.byType(OrderPage), findsOneWidget);
    await tester.tap(find.text('Jar').first);
    await tester.pump();
    expect(find.byType(OrderPage), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
