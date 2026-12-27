// Draws the 3D shelf through Flutter GPU: run with
// `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu`. Without it, it skips.
@Tags(['gpu'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart' show loadSdkFonts;
import 'package:provider/provider.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/state/shop_controller.dart';
import 'package:shop/src/ui/shop_page.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../support/shop_tests.dart';

void main() {
  final noGpu = setUpGpu();

  testWidgets(
    'a tap on the tree shakes it; one on the snow by the digger digs there',
    (tester) async {
      if (noGpu() case final missing?) {
        return markTestSkipped('needs Flutter GPU: $missing');
      }
      insets(tester, 47, 34);
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      final shelf = await diskShelf(tester);
      // The shop's own fonts, as on a phone: the test font draws every letter as wide as it is
      // tall.
      await loadSdkFonts(tester);
      await tester.pumpWidget(shopWithShelf(shelf, clock: testClock(tester)));
      // Long enough for the toys to land on the shelf and settle, a frame at a time: the engine
      // moves a long gap between frames in short steps.
      await frames(tester, 3500);
      final page = tester.element(find.byType(ShopPage));
      final stage = page.read<ShopStage>();
      final controller = page.read<ShopController>();
      expect(stage.loadError, isNull);
      expect(shelfShows(tester), isTrue);
      expect(stage.centreToy, 'digger');

      // The tree's upper branches, above the digger at the front.
      final tree = stage.scenePoint(vm.Vector3(0, 1.75, 0))!;
      expect(stage.treeAt(tree), isTrue, reason: 'the tree is under $tree');
      expect(stage.toyAt(tree), isNull, reason: 'no toy is under the tree tap');
      expect(stage.snowAt(tree), isNull);

      // The floor in front of the digger, off its tracks: 0.62 from its slew axis, ahead of it.
      final snow = stage.partPoint(
        'digger',
        'tracks',
        vm.Vector3(0.05, 0, 0.62),
      )!;
      final dig = stage.snowAt(snow);
      expect(dig, isNotNull, reason: 'the snow is under $snow');
      expect(dig!.distance, closeTo(0.62, 0.03));
      expect(
        dig.angle,
        closeTo(-85.4, 3),
        reason: 'ahead of the digger is towards its front',
      );

      // On the digger itself it opens the digger's page, not digs.
      final body = stage.partPoint('digger', 'body', vm.Vector3(0, 0.15, 0))!;
      expect(stage.snowAt(body), isNull);
      expect(stage.toyAt(body), 'digger');

      await tester.tapAt(tree);
      await frames(tester, 160);
      await frames(tester, 440);
      await tester.tapAt(snow);
      await frames(tester, 1350);
      await frames(tester, 500);
      await frames(tester, 950);
      await frames(tester, 1200);
      expect(controller.state.open, isNull, reason: 'neither tap opens a toy');
      await tester.tapAt(body);
      await frames(tester, 100);
      expect(controller.state.open, 'digger');
      await frames(tester, 1900);
      controller.closeProduct();
      await frames(tester, 1800);
      // The train, which puffs smoke as it goes.
      stage.bringToCentre('train');
      await frames(tester, 900);
      controller.pick('train');
      await frames(tester, 1500);
      await frames(tester, 1500);
    },
  );
}
