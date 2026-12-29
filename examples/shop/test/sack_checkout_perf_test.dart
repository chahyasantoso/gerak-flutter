import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart'
    show EngineObserver, EngineStats, InspectableEngine;
import 'package:gerak_flutter/src/as_picture.dart' show RenderAsPicture;
import 'package:gerak_flutter/testing.dart';
import 'package:material_ui/material_ui.dart' show Material;
import 'package:provider/provider.dart';
import 'package:shop/app.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/ui/checkout_screen.dart';
import 'package:shop/src/ui/parts/sack_button.dart';
import 'package:shop/src/ui/product_screen.dart';
import 'package:shop/src/ui/sack_screen.dart';
import 'package:shop/src/ui/shop_page.dart';
import 'package:shop/src/ui/top_bar.dart';

import 'support/shop_tests.dart';

Future<void> _noGpu() async => throw StateError('no Flutter GPU in this test');

class _EngineTickCounter extends EngineObserver {
  final Map<InspectableEngine, int> ticks = LinkedHashMap.identity();
  final Map<InspectableEngine, int> writes = LinkedHashMap.identity();

  void reset() {
    ticks.clear();
    writes.clear();
  }

  @override
  void onTick(InspectableEngine engine, double now, EngineStats stats) {
    ticks[engine] = (ticks[engine] ?? 0) + 1;
    writes[engine] = (writes[engine] ?? 0) + stats.writesLastTick;
  }
}

double _drawnScale(RenderObject box, RenderObject root) {
  final m = box.getTransformTo(root).storage;
  final w = m[15] == 0 ? 1.0 : m[15].abs();
  final across = math.sqrt(m[0] * m[0] + m[1] * m[1]);
  final down = math.sqrt(m[4] * m[4] + m[5] * m[5]);
  return math.max(across, down) / w;
}

void main() {
  group('sack and checkout smoothness', () {
    testWidgets(
      'opening the sack avoids sheet repaints, opacity layers, scrim rebuilds, and frame-2 rebuilds',
      (tester) async {
        final phone = phones[1];
        insets(tester, phone.top, phone.bottom);
        tester.view
          ..physicalSize = phone.size * 3
          ..devicePixelRatio = 3;
        await loadSdkFonts(tester);

        final counter = _EngineTickCounter();
        final prev = EngineObserver.debugObserver;
        EngineObserver.debugObserver = counter;
        addTearDown(() => EngineObserver.debugObserver = prev);

        await tester.pumpWidget(
          ShopApp(initialize: _noGpu, night: true, clock: testClock(tester)),
        );
        await frames(tester, 2000);

        final shopEl = tester.element(find.byType(ShopPage));
        final stage = shopEl.read<ShopStage>();
        Finder key(String name) =>
            find.byKey(ValueKey<String>(name), skipOffstage: false);

        // Put two toys in different colourways into the sack.
        await tester.tap(key('card digger/0'));
        await frames(tester, 1000);
        await tester.tap(key('add to sack'));
        await frames(tester, 2000);
        await tester.tap(key('colour 1'));
        await frames(tester, 600);
        await tester.tap(key('add to sack'));
        await frames(tester, 2000);
        await tester.tap(key('product back'));
        await frames(tester, 1500);

        // Thumbnails were precached when adding to sack, before the sack ever opens.
        final px = (72 * 3.0).round();
        final cache = PaintingBinding.instance.imageCache;
        for (final colourway in [0, 1]) {
          final provider = ResizeImage(
            AssetImage(thumbAsset('digger', colourway)),
            width: px,
            height: px,
          );
          final imageKey = await tester.runAsync(
            () => provider.obtainKey(ImageConfiguration.empty),
          );
          expect(
            cache.containsKey(imageKey!),
            isTrue,
            reason: 'thumbnail digger-$colourway should be precached',
          );
        }

        counter.reset();
        final mastheadTracker = RepaintTracker.of(
          tester.renderObject(find.byType(Masthead)),
        );

        // Frame 1 (offstage build/layout) and Frame 2 (first visible frame).
        await tester.tap(key('sack button'));
        await tester.pump();
        final listF1 = tester.widget<SingleChildScrollView>(key('sack list'));
        await tester.pump(const Duration(microseconds: 16667));
        final listF2 = tester.widget<SingleChildScrollView>(key('sack list'));
        expect(
          identical(listF1, listF2),
          isTrue,
          reason: 'SackScreen should not rebuild on frame 2 for _fits',
        );

        final sackStage = stage.activeSack!;
        expect(
          sackStage.engine.inspectAll().length,
          lessThanOrEqualTo(50),
          reason: 'lazy RollingCount/SwapText keep initial engine elements low',
        );

        final sheetTracker = RepaintTracker.of(
          tester.renderObject<RenderRepaintBoundary>(
            find
                .descendant(
                  of: key('sack sheet'),
                  matching: find.byType(RepaintBoundary, skipOffstage: false),
                )
                .first,
          ),
        );
        final lineTracker = RepaintTracker.of(
          tester.renderObject(key('line digger/0/0')),
        );
        final headerTracker = RepaintTracker.of(
          tester.renderObject(find.byType(Sack, skipOffstage: false)),
        );
        expect(identical(lineTracker.boundary, sheetTracker.boundary), isFalse);
        expect(headerTracker.boundary, isA<RenderAsPicture>());

        var prevScrim = tester.widget(key('sack scrim'));
        var scrimRebuilds = 0;
        var opacityLayerFrames = 0;

        for (var f = 3; f <= 41; f++) {
          await tester.pump(const Duration(microseconds: 16667));

          sheetTracker.sample();
          lineTracker.sample();
          headerTracker.sample();
          mastheadTracker.sample();

          final curScrim = tester.widget(key('sack scrim'));
          if (!identical(curScrim, prevScrim)) scrimRebuilds++;
          prevScrim = curScrim;

          opacityLayerFrames += fractionalOpacityLayerCount(tester);
        }

        expect(
          sheetTracker.repaints,
          0,
          reason: 'sack sheet must not repaint mid-slide',
        );
        expect(
          lineTracker.repaints,
          0,
          reason: 'cart line tiles must stay cached',
        );
        expect(
          headerTracker.repaints,
          lessThanOrEqualTo(1),
          reason: 'scaling sack header should stay pictured until scale 1',
        );
        expect(
          mastheadTracker.repaints,
          0,
          reason: 'covered masthead must not repaint',
        );
        expect(scrimRebuilds, 0, reason: 'scrim must paint without rebuilding');
        expect(
          opacityLayerFrames,
          0,
          reason: 'no fractional OpacityLayer saveLayers during Sack open',
        );
        expect(
          counter.writes[stage.engine] ?? 0,
          0,
          reason: 'background ShopStage.engine must not write while Sack opens',
        );
        expect(
          stage.engine.inspectAll().where((e) => e.awake),
          isEmpty,
          reason: 'ShopStage.engine must sleep while Sack is open',
        );
      },
    );

    testWidgets(
      'opening checkout avoids sheet repaints, sack repaints, live text scaling, opacity layers, and hidden rebuilds',
      (tester) async {
        final phone = phones[1];
        insets(tester, phone.top, phone.bottom);
        tester.view
          ..physicalSize = phone.size * 3
          ..devicePixelRatio = 3;
        await loadSdkFonts(tester);

        final counter = _EngineTickCounter();
        final prev = EngineObserver.debugObserver;
        EngineObserver.debugObserver = counter;
        addTearDown(() => EngineObserver.debugObserver = prev);

        await tester.pumpWidget(
          ShopApp(initialize: _noGpu, night: true, clock: testClock(tester)),
        );
        await frames(tester, 2000);

        final shopEl = tester.element(find.byType(ShopPage));
        final stage = shopEl.read<ShopStage>();
        Finder key(String name) =>
            find.byKey(ValueKey<String>(name), skipOffstage: false);

        // Open product, add to sack, open sack over product page.
        await tester.tap(key('card digger/0'));
        await frames(tester, 1500);
        await tester.tap(key('add to sack'));
        await frames(tester, 2000);
        await tester.tap(key('product sack'));
        await frames(tester, 1000);

        final sackSheetTracker = RepaintTracker.of(
          tester.renderObject<RenderRepaintBoundary>(
            find
                .descendant(
                  of: key('sack sheet'),
                  matching: find.byType(RepaintBoundary, skipOffstage: false),
                )
                .first,
          ),
        );
        final mastheadTracker = RepaintTracker.of(
          tester.renderObject(find.byType(Masthead, skipOffstage: false)),
        );

        counter.reset();
        await tester.tap(key('checkout'));
        await tester.pump();
        await tester.pump(const Duration(microseconds: 16667));

        final ckStage = stage.activeCheckout!;
        expect(
          ckStage.engine.inspectAll().length,
          lessThanOrEqualTo(52),
          reason:
              'OrderStage is lazy and SwapText/RollingCount avoid eager nodes',
        );

        final ckSheetTracker = RepaintTracker.of(
          tester.renderObject(
            find
                .descendant(
                  of: find.byType(CheckoutScreen, skipOffstage: false),
                  matching: find.byType(Material, skipOffstage: false),
                )
                .first,
          ),
        );
        final root = tester.binding.renderViews.first;

        sackSheetTracker.reset();
        mastheadTracker.reset();

        var opacityLayerFrames = 0;
        final liveTotalScales = <int>{};

        for (var f = 3; f <= 37; f++) {
          await tester.pump(const Duration(microseconds: 16667));

          ckSheetTracker.sample();
          sackSheetTracker.sample();
          mastheadTracker.sample();
          opacityLayerFrames += fractionalOpacityLayerCount(tester);

          final totalParas = tester.renderObjectList<RenderParagraph>(
            find.descendant(
              of: key('checkout total'),
              matching: find.byType(RichText),
            ),
          );
          for (final p in totalParas) {
            var pictured = false;
            for (RenderObject? at = p.parent; at != null; at = at.parent) {
              if (at is RenderAsPicture && at.showsPicture) {
                pictured = true;
                break;
              }
            }
            if (!pictured) {
              liveTotalScales.add((_drawnScale(p, root) * 600).round());
            }
          }
        }

        expect(
          ckSheetTracker.repaints,
          0,
          reason: 'checkout sheet (Material elevation 8 + form) must not repaint mid-slide',
        );
        expect(
          sackSheetTracker.repaints,
          0,
          reason: 'tapping Checkout button must not repaint SackScreen sheet behind Checkout',
        );
        expect(mastheadTracker.repaints, 0);
        expect(
          liveTotalScales.length,
          lessThanOrEqualTo(1),
          reason: 'checkout total must scale as a picture, not re-rasterize live glyphs',
        );
        expect(
          opacityLayerFrames,
          0,
          reason: 'no fractional OpacityLayer saveLayers during Checkout open',
        );
        expect(
          counter.ticks[stage.engine] ?? 0,
          0,
          reason: 'ShopStage.engine must sleep while Checkout opens over Product & Sack',
        );
        expect(stage.engine.inspectAll().where((e) => e.awake), isEmpty);

        // Keyboard viewInsets animating in Checkout must not rebuild hidden Sack or Product screens.
        final sackListBefore = tester.widget(key('sack list'));
        final productSheetBefore = tester.widget(key('product sheet'));
        for (var i = 1; i <= 5; i++) {
          tester.view.viewInsets = FakeViewPadding(bottom: i * 50.0 * 3);
          await tester.pump(const Duration(microseconds: 16667));
        }
        expect(
          identical(tester.widget(key('sack list')), sackListBefore),
          isTrue,
        );
        expect(
          identical(tester.widget(key('product sheet')), productSheetBefore),
          isTrue,
        );
        expect(find.byType(ProductScreen, skipOffstage: false), findsOneWidget);
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pump();
      },
    );

    testWidgets(
      'checkScene(checkCost: true) passes with zero costly opacity, resized text, or awake background elements while Sack or Checkout is open',
      (tester) async {
        final phone = phones[1];

        final sackOpenScript = SceneScript.parse('''{"steps": [
          {"wait": 1800},
          {"tap": {"key": "card digger/0"}},
          {"wait": 1000},
          {"tap": {"key": "add to sack"}},
          {"wait": 2000},
          {"tap": {"key": "product back"}},
          {"wait": 1500},
          {"tap": {"key": "sack button"}},
          {"wait": 1000}
        ]}''');
        final sackOpen = await checkScene(
          tester,
          () => ShopApp(initialize: _noGpu, night: true),
          sackOpenScript,
          size: phone.size,
          padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
          allowOverlap: const {'hat', ...sackOverlap},
          checkCost: true,
          // ProductStage.tour is a paused manual-clock Timeline whose single element starts awake
          // at t = 0 without ticking; all live engines (ShopStage, SackSheetStage) have 0 awake.
          maxAwakeAtRest: 1,
          resizedTextLetters: 1,
          maxTextSizes: 2,
        );
        expect(sackOpen.clean, isTrue, reason: '$sackOpen');
        expect(sackOpen.awakeAtRest, lessThanOrEqualTo(1), reason: '$sackOpen');

        final checkoutOpenScript = SceneScript.parse('''{"steps": [
          {"wait": 1800},
          {"tap": {"key": "card digger/0"}},
          {"wait": 1000},
          {"tap": {"key": "add to sack"}},
          {"wait": 2000},
          {"tap": {"key": "product sack"}},
          {"wait": 900},
          {"tap": {"key": "checkout"}},
          {"wait": 1000}
        ]}''');
        final checkoutOpen = await checkScene(
          tester,
          () => ShopApp(initialize: _noGpu, night: true),
          checkoutOpenScript,
          size: phone.size,
          padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
          allowOverlap: const {'hat', ...checkoutOverlap},
          checkCost: true,
          maxAwakeAtRest: 1,
          resizedTextLetters: 1,
          maxTextSizes: 2,
        );
        expect(checkoutOpen.clean, isTrue, reason: '$checkoutOpen');
        expect(
          checkoutOpen.awakeAtRest,
          lessThanOrEqualTo(1),
          reason: '$checkoutOpen',
        );

        final sackWalkCost = await checkScene(
          tester,
          () => ShopApp(initialize: _noGpu, night: true),
          sackWalk,
          size: phone.size,
          padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
          allowOverlap: const {'hat', ...sackOverlap},
          checkCost: true,
          resizedTextLetters: 1,
          maxTextSizes: 2,
          // sackWalk ends back on ProductPage where sky loops (snow/sleigh/stars) run.
          maxAwakeAtRest: 6,
        );
        expect(
          sackWalkCost.structuredFindings.whereType<CostlyOpacityFinding>(),
          isEmpty,
          reason: '$sackWalkCost',
        );
        expect(
          sackWalkCost.structuredFindings.whereType<ResizedTextFinding>(),
          isEmpty,
          reason: '$sackWalkCost',
        );
        expect(
          sackWalkCost.structuredFindings.whereType<SamePictureFinding>(),
          isEmpty,
          reason: '$sackWalkCost',
        );
        expect(sackWalkCost.clean, isTrue, reason: '$sackWalkCost');

        final checkoutWalkCost = await checkScene(
          tester,
          () => ShopApp(initialize: _noGpu, night: true),
          checkoutWalk,
          size: phone.size,
          padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
          allowOverlap: const {'hat', ...checkoutOverlap},
          checkCost: true,
          maxAwakeAtRest: 1,
          resizedTextLetters: 1,
          maxTextSizes: 2,
        );
        expect(
          checkoutWalkCost.structuredFindings.whereType<CostlyOpacityFinding>(),
          isEmpty,
          reason: '$checkoutWalkCost',
        );
        expect(
          checkoutWalkCost.structuredFindings.whereType<ResizedTextFinding>(),
          isEmpty,
          reason: '$checkoutWalkCost',
        );
        expect(
          checkoutWalkCost.structuredFindings.whereType<SamePictureFinding>(),
          isEmpty,
          reason: '$checkoutWalkCost',
        );
        expect(checkoutWalkCost.clean, isTrue, reason: '$checkoutWalkCost');
      },
    );
  });
}
