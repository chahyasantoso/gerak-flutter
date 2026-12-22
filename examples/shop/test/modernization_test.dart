import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:provider/provider.dart';
import 'package:shop/app.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/ui/shop_page.dart';

import 'support/shop_tests.dart';

void main() {
  group('shop modernization', () {
    Future<void> noGpu() async =>
        throw StateError('no Flutter GPU in this test');

    testWidgets(
      'checkScene calm and cost checks pass on reduced-motion shop front and product flow',
      (tester) async {
        final frontReport = await checkScene(
          tester,
          () => ShopApp(initialize: noGpu, night: true, reduced: true),
          browseWalk,
          calm: true,
          checkCost: true,
          maxAwakeAtRest: 8,
          size: const Size(390, 844),
          padding: const EdgeInsets.only(top: 47, bottom: 34),
          allowOverlap: const {'hat'},
        );
        expect(frontReport.errors, isEmpty, reason: '$frontReport');
        expect(frontReport.jumps, isEmpty, reason: '$frontReport');
        expect(
          frontReport.structuredFindings.whereType<ReducedTravelFinding>(),
          isEmpty,
          reason: '$frontReport',
        );
        expect(
          frontReport.structuredFindings.whereType<AutoMotionFinding>(),
          isEmpty,
          reason: '$frontReport',
        );
        expect(
          frontReport.structuredFindings.whereType<CostlyOpacityFinding>(),
          isEmpty,
          reason: '$frontReport',
        );
        expect(frontReport.clean, isTrue, reason: '$frontReport');

        final productReport = await checkScene(
          tester,
          () => ShopApp(initialize: noGpu, night: true, reduced: true),
          productWalk,
          calm: true,
          size: const Size(390, 844),
          padding: const EdgeInsets.only(top: 47, bottom: 34),
          allowOverlap: const {'hat', ...productOverlap},
          // Deliberate scroll-linked sticky header scale-to-fit while scrolling the sheet.
          allowReducedTravel: const {'header name', 'header price'},
        );
        expect(productReport.errors, isEmpty, reason: '$productReport');
        expect(
          productReport.structuredFindings.whereType<ReducedTravelFinding>(),
          isEmpty,
          reason: '$productReport',
        );
        expect(
          productReport.structuredFindings.whereType<AutoMotionFinding>(),
          isEmpty,
          reason: '$productReport',
        );
        expect(productReport.clean, isTrue, reason: '$productReport');
      },
    );

    testWidgets('captures motion-timed cues during shop interactions', (
      tester,
    ) async {
      final cueWalk = SceneScript.parse('''{"steps": [
        {"wait": 1800},
        {"tap": {"key": "card digger/0"}},
        {"wait": 200},
        {"tap": {"key": "look closer digger"}},
        {"wait": 1000},
        {"tap": {"key": "add to sack"}},
        {"wait": 2100},
        {"tap": {"key": "product back"}},
        {"wait": 700},
        {"tap": {"key": "chip classics"}},
        {"wait": 400}
      ]}''');

      final report = await checkScene(
        tester,
        () => ShopApp(initialize: noGpu, night: true),
        cueWalk,
        size: const Size(390, 844),
        padding: const EdgeInsets.only(top: 47, bottom: 34),
        allowOverlap: const {'hat', ...productOverlap},
      );
      expect(report.errors, isEmpty, reason: '$report');
      final cueNames = [for (final cue in report.cues) cue.name];
      expect(cueNames, contains('tap'), reason: '$cueNames');
      expect(cueNames, contains('tick'), reason: '$cueNames');
      expect(cueNames, contains('land'), reason: '$cueNames');
    });

    testWidgets(
      'mounts GerakStageScope, MotionPolicy.reduced, and GerakHapticCueSink',
      (tester) async {
        await tester.pumpWidget(
          ShopApp(initialize: noGpu, night: true, reduced: true),
        );
        await tester.pump();

        final ctx = tester.element(find.byType(ShopPage));
        final stage = Provider.of<ShopStage>(ctx, listen: false);
        expect(
          identical(GerakStageScope.maybeOf(ctx), stage.gerakStage),
          isTrue,
        );
        expect(stage.engine.policy, equals(MotionPolicy.reduced));
        expect(find.byType(GerakHapticCueSink), findsAtLeastNWidgets(1));
      },
    );

    testWidgets(
      'PauseWhenHidden pauses ambient and skyTime on app background and resumes',
      (tester) async {
        await tester.pumpWidget(ShopApp(initialize: noGpu, night: true));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final ctx = tester.element(find.byType(ShopPage));
        final stage = Provider.of<ShopStage>(ctx, listen: false);
        expect(stage.ambient.running, isTrue);
        expect(stage.skyTime.running, isTrue);

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        expect(stage.ambient.running, isFalse);
        expect(stage.skyTime.running, isFalse);

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(stage.ambient.running, isTrue);
        expect(stage.skyTime.running, isTrue);
      },
    );

    testWidgets(
      'GerakPerfOverlay and GerakInspector run cleanly on ShopApp without ReplayError',
      (tester) async {
        final savedDilation = timeDilation;
        try {
          await tester.pumpWidget(
            ShopApp(
              initialize: noGpu,
              night: true,
              showPerfOverlay: true,
              showInspector: true,
            ),
          );
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }

          final ctx = tester.element(find.byType(ShopPage));
          final stage = Provider.of<ShopStage>(ctx, listen: false);

          expect(find.byType(GerakPerfOverlay), findsOneWidget);
          expect(find.byType(GerakInspector), findsOneWidget);
          expect(find.textContaining('awake'), findsOneWidget);

          await tester.tap(
            find.byKey(const ValueKey('gerak inspector speed 0.25x')),
          );
          await tester.pump();
          expect(timeDilation, equals(4.0));

          await tester.tap(
            find.byKey(const ValueKey('gerak inspector freeze')),
          );
          await tester.pump();
          expect(stage.engine.debugFrozen, isTrue);
          expect(find.byType(Scrubber), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          expect(stage.engine.debugFrozen, isFalse);
          expect(timeDilation, equals(savedDilation));
          expect(tester.takeException(), isNull);
        } finally {
          timeDilation = savedDilation;
        }
      },
    );
  });
}
