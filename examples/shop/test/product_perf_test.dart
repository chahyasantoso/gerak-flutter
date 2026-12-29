import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show AsPicture;
import 'package:gerak_flutter/testing.dart';
import 'package:shop/app.dart';
import 'package:shop/src/ui/parts/colour_dots.dart';
import 'package:shop/src/ui/product_screen.dart';
import 'package:shop/src/ui/shop_page.dart';
import 'package:shop/src/ui/top_bar.dart';
import 'package:shop/src/ui/toy_carousel.dart';

import 'support/shop_tests.dart';

Future<void> _noGpu() async => throw StateError('no Flutter GPU in this test');

void main() {
  group('product page open and close smoothness', () {
    testWidgets(
      'opening and closing the product page avoids opacity layers, route repaints, '
      'Hero dot repaints, LookButton rebuilds, full-screen staging rebuilds, and scrolled Viewport repaints',
      (tester) async {
        final phone = phones[1];
        insets(tester, phone.top, phone.bottom);
        tester.view
          ..physicalSize = phone.size * 3
          ..devicePixelRatio = 3;
        await loadSdkFonts(tester);

        await tester.pumpWidget(
          ShopApp(initialize: _noGpu, night: true, clock: testClock(tester)),
        );
        // Let initial shop front drop & underdamped Santa hat landing spring settle cleanly.
        await frames(tester, 3200);

        Finder key(String name) =>
            find.byKey(ValueKey<String>(name), skipOffstage: false);

        // Verify ToyTile directional bleedInsets avoid wasting vertical bitmap area.
        for (final el in find.byType(ToyTile).evaluate()) {
          final tile = el.widget as ToyTile;
          final pic = tester.widget<AsPicture>(
            find.descendant(
              of: find.byWidget(tile),
              matching: find.byType(AsPicture),
            ),
          );
          final bleed = pic.bleedInsets!;
          expect(bleed.top, 0);
          expect(bleed.bottom, 0);
          if (tile.page == 0) {
            expect(bleed, EdgeInsets.zero);
          }
        }

        // Verify SantaHatPainter does not repaint during idle hat wobble on ShopFront.
        final hatPaintFinder = find.descendant(
          of: find.byType(Masthead),
          matching: find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is SantaHatPainter,
          ),
        );
        final hatTracker = RepaintTracker.of(
          tester.renderObject(hatPaintFinder),
        );
        for (var f = 0; f < 20; f++) {
          await tester.pump(const Duration(microseconds: 16667));
          hatTracker.sample();
        }
        expect(
          hatTracker.repaints,
          0,
          reason: 'hat rotation wobble must not repaint SantaHatPainter',
        );

        final shopRouteTracker = RepaintTracker.of(
          tester.renderObject(find.byType(ShopPage)),
        );

        // Track widget rebuilds during Product Open.
        var productScreenRebuilds = 0;
        var lookButtonRebuilds = 0;
        final prevRebuild = debugOnRebuildDirtyWidget;
        debugOnRebuildDirtyWidget = (Element e, bool builtOnce) {
          if (builtOnce && e.widget is ProductScreen) productScreenRebuilds++;
          if (builtOnce && e.widget is LookButton) lookButtonRebuilds++;
          prevRebuild?.call(e, builtOnce);
        };

        try {
          // --- PRODUCT OPEN ---
          shopRouteTracker.reset();
          var maxOpacityOpen = 0;
          RepaintTracker? heroDotsTracker;
          RepaintTracker? sheetOuterTracker;

          await tester.tap(key('card digger/0'));
          for (var f = 1; f <= 48; f++) {
            await tester.pump(const Duration(microseconds: 16667));

            final op = fractionalOpacityLayerCount(tester);
            if (op > maxOpacityOpen) maxOpacityOpen = op;

            shopRouteTracker.sample();

            // Track the Hero shuttle's ColourDots RepaintBoundary once mounted.
            final shuttleDots = find.descendant(
              of: find.byType(FittedBox),
              matching: find.byType(ColourDots),
            );
            if (shuttleDots.evaluate().isNotEmpty) {
              final b = repaintBoundaryOf(
                tester.renderObject(shuttleDots.first),
              );
              if (heroDotsTracker == null ||
                  !identical(b, heroDotsTracker.boundary)) {
                heroDotsTracker = RepaintTracker.of(b);
              } else {
                heroDotsTracker.sample();
              }
            }

            // Track the sheet's outer DecoratedBox (BoxShadow) boundary after F2.
            if (f == 2) {
              final sheetScroll = find.byKey(
                const ValueKey<String>('product sheet'),
              );
              final innerBoundary = repaintBoundaryOf(
                tester.renderObject(sheetScroll),
              );
              sheetOuterTracker = RepaintTracker.of(innerBoundary.parent!);
            } else if (f > 2) {
              sheetOuterTracker?.sample();
            }
          }

          expect(
            maxOpacityOpen,
            0,
            reason: 'Product open must not create fractional OpacityLayers',
          );
          expect(
            shopRouteTracker.repaints,
            0,
            reason:
                'ShopPage route boundary must not repaint during Product open',
          );
          expect(
            productScreenRebuilds,
            0,
            reason: 'Deferred section staging must not rebuild ProductScreen',
          );
          expect(
            lookButtonRebuilds,
            0,
            reason: 'LookButton fades as a picture without widget rebuilds',
          );
          expect(
            heroDotsTracker?.repaints ?? 0,
            0,
            reason:
                'Hero spinningDots ColourDots must stay cached during flight',
          );
          expect(
            sheetOuterTracker?.repaints ?? 0,
            0,
            reason:
                'Product sheet BoxShadow boundary must not repaint after F2',
          );
          // Deferred sections are mounted after staging finishes.
          expect(key('size 1'), findsOneWidget);
          expect(key('tour play'), findsOneWidget);

          // Settle, scroll down to shrink the header and reveal Inside, then close.
          await frames(tester, 600);
          await tester.drag(key('product sheet'), const Offset(0, -450));
          await frames(tester, 700);

          // --- PRODUCT CLOSE (SCROLLED) ---
          lookButtonRebuilds = 0;
          var maxOpacityClose = 0;
          heroDotsTracker = null;

          RenderObject? viewportRo;
          void findVp(RenderObject ro) {
            if (ro is RenderViewport) viewportRo = ro;
            if (viewportRo == null) ro.visitChildren(findVp);
          }

          findVp(tester.renderObject(key('product sheet')));
          expect(viewportRo, isNotNull);
          RepaintTracker? vpTracker;

          shopRouteTracker.reset();
          await tester.tap(key('product back'));
          for (var f = 1; f <= 42; f++) {
            await tester.pump(const Duration(microseconds: 16667));

            final op = fractionalOpacityLayerCount(tester);
            if (op > maxOpacityClose) maxOpacityClose = op;

            shopRouteTracker.sample();

            final shuttleDots = find.descendant(
              of: find.byType(FittedBox),
              matching: find.byType(ColourDots),
            );
            if (shuttleDots.evaluate().isNotEmpty) {
              final b = repaintBoundaryOf(
                tester.renderObject(shuttleDots.first),
              );
              if (heroDotsTracker == null ||
                  !identical(b, heroDotsTracker.boundary)) {
                heroDotsTracker = RepaintTracker.of(b);
              } else {
                heroDotsTracker.sample();
              }
            }

            if (viewportRo!.attached) {
              if (f == 2) {
                vpTracker = RepaintTracker.of(viewportRo!);
              } else if (f > 2) {
                vpTracker?.sample();
              }
            }
          }

          expect(
            maxOpacityClose,
            0,
            reason: 'Product close must not create fractional OpacityLayers',
          );
          expect(
            shopRouteTracker.repaints,
            0,
            reason:
                'ShopPage route boundary must not repaint during Product close',
          );
          expect(
            lookButtonRebuilds,
            0,
            reason: 'LookButton must not rebuild during Product close',
          );
          expect(
            heroDotsTracker?.repaints ?? 0,
            0,
            reason:
                'Hero spinningDots ColourDots must stay cached during close',
          );
          expect(
            vpTracker?.repaints ?? 0,
            0,
            reason: 'Scrolled Product close must isolate header updates from CustomScrollView Viewport',
          );
          expect(find.byType(ProductScreen), findsNothing);
        } finally {
          debugOnRebuildDirtyWidget = prevRebuild;
        }
      },
    );

    testWidgets(
      'checkScene(checkCost: true) passes cleanly on productWalk with zero resized text or costly opacity',
      (tester) async {
        final phone = phones[1];
        final report = await checkScene(
          tester,
          () => ShopApp(initialize: _noGpu, night: true),
          productWalk,
          size: phone.size,
          padding: EdgeInsets.only(top: phone.top, bottom: phone.bottom),
          allowOverlap: const {'hat', ...productOverlap},
          idle: const {'hat'},
          checkCost: true,
          // productWalk ends on ShopFront where sky loops (snow/sleigh/stars) and hat wobble run.
          maxAwakeAtRest: 99,
        );
        expect(report.errors, isEmpty, reason: '$report');
        expect(
          report.structuredFindings.whereType<CostlyOpacityFinding>(),
          isEmpty,
          reason: '$report',
        );
        expect(
          report.structuredFindings.whereType<ResizedTextFinding>(),
          isEmpty,
          reason: '$report',
        );
        expect(
          report.structuredFindings.whereType<SamePictureFinding>(),
          isEmpty,
          reason: '$report',
        );
        expect(report.clean, isTrue, reason: '$report');
      },
    );
  });
}
