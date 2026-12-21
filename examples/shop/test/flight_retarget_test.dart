import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show RouteFlight;
import 'package:gerak_flutter/testing.dart';
import 'package:shop/app.dart';
import 'package:shop/src/ui/shop_page.dart';

import 'support/shop_tests.dart';

void main() {
  Future<void> noGpu() async => throw StateError('no Flutter GPU in this test');

  testWidgets(
    'popping a product page early mid-flight reverses flights with zero jumps',
    (tester) async {
      final phone = phones[1];
      var flyingAtPop = false;
      final report = await checkScene(
        tester,
        () => ShopApp(initialize: noGpu, night: true),
        SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"tap": {"key": "look closer digger"}},
  {"wait": 60},
  {"frame": "pop mid-flight"},
  {"wait": 1000}
], "settle": 1000}'''),
        size: phone.size,
        padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
        allowOverlap: const {'hat', ...productOverlap},
        idle: const {'hat'},
        atFrame: (label) async {
          if (label == 'pop mid-flight') {
            final flights = RouteFlight.of(
              tester.element(find.byType(ShopPage)),
            );
            flyingAtPop =
                flights.isFlying('name digger') &&
                flights.isFlying('price digger');
            expect(await tester.binding.handlePopRoute(), isTrue);
          }
        },
      );
      expect(flyingAtPop, isTrue, reason: 'both text flights active at pop');
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.jumps, isEmpty, reason: '$report');
    },
  );

  testWidgets(
    'tapping back mid-flight while product page opens reverses flights with zero jumps',
    (tester) async {
      final phone = phones[1];
      var flyingAtBackTap = false;
      final report = await checkScene(
        tester,
        () => ShopApp(initialize: noGpu, night: true),
        SceneScript.parse('''{"steps": [
  {"wait": 1800},
  {"tap": {"key": "look closer digger"}},
  {"wait": 400},
  {"frame": "before back tap"},
  {"tap": {"key": "product back"}},
  {"wait": 1000}
], "settle": 1000}'''),
        size: phone.size,
        padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
        allowOverlap: const {'hat', ...productOverlap},
        idle: const {'hat'},
        atFrame: (label) async {
          if (label == 'before back tap') {
            final flights = RouteFlight.of(
              tester.element(find.byType(ShopPage)),
            );
            flyingAtBackTap =
                flights.isFlying('name digger') &&
                flights.isFlying('price digger');
          }
        },
      );
      expect(
        flyingAtBackTap,
        isTrue,
        reason: 'both text flights still active when tapping product back',
      );
      expect(report.errors, isEmpty, reason: '$report');
      expect(report.jumps, isEmpty, reason: '$report');
    },
  );
}
