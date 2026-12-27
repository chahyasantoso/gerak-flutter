import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shop/app.dart';
import 'package:shop/src/motion/shop_stage.dart';
import 'package:shop/src/motion/sky.dart';
import 'package:shop/src/motion/specks.dart';
import 'package:shop/src/motion/sprites.dart';
import 'package:shop/src/ui/sprite_painter.dart';
import 'package:shop/src/ui/stage_view.dart';

import '../support/shop_tests.dart' show testClock;

/// A writer that only keeps the poses it is given.
SpriteWriter<N> _writer<N extends Object>(
  SpriteSheet sheet,
  Map<N, Pose> poses,
) => SpriteWriter<N>(
  image: sheet.image,
  sprite: (node, pose) {
    poses[node] = pose;
    return Rect.zero;
  },
);

/// Has [writer] paint, which asks for the sprite of each node that shows.
void _paint(CanvasWriter<Object> writer) {
  final recorder = ui.PictureRecorder();
  writer.paint(Canvas(recorder));
  recorder.endRecording().dispose();
}

void main() {
  test('every sprite is drawn inside its cell, clear of its edge', () async {
    final sheet = drawSpriteSheet();
    addTearDown(sheet.dispose);
    final pixels = (await sheet.image.toByteData())!;
    int alphaAt(int x, int y) =>
        pixels.getUint8((y * sheet.image.width + x) * 4 + 3);
    for (final sprite in ShopSprite.values) {
      expect(sprite.reach, lessThanOrEqualTo(SpriteSheet.cell / 2));
      for (final night in [true, false]) {
        final rect = sheet.rectOf(sprite, night: night);
        final middle = rect.center;
        expect(
          alphaAt(middle.dx.round(), middle.dy.round()),
          greaterThan(0),
          reason: '$sprite, night $night, has a middle',
        );
        for (var x = rect.left.ceil(); x < rect.right.floor(); x++) {
          for (final y in [rect.top.ceil(), rect.bottom.floor() - 1]) {
            expect(alphaAt(x, y), 0, reason: '$sprite, night $night, at $x $y');
          }
        }
      }
    }
  });

  test('the snow is one node, and each of its flakes a sprite', () {
    final sheet = drawSpriteSheet();
    addTearDown(sheet.dispose);
    final shown = <FlakeWay, Pose>{};
    var opacity = 1.0;
    final writer = SnowWriter(_writer(sheet, shown), opacity: () => opacity);
    addTearDown(writer.dispose);
    final snow = Snow(snowfall());

    writer
      ..write(snow, const {'t': 1500})
      ..flush();
    _paint(writer.canvas);
    expect(shown.keys, unorderedEquals(snow.flakes));
    final flake = snow.flakes.first;
    expect(shown[flake]!['x'], flake.xAt(1500));
    expect(shown[flake]!['y'], flake.yAt(1500));
    expect(shown[flake]!['scale'], flake.scale);

    opacity = 0.4;
    writer.fade();
    _paint(writer.canvas);
    expect(shown[flake]!['opacity'], 0.4);
    expect(shown[flake]!['y'], flake.yAt(1500));

    writer.detach(snow);
    expect(writer.canvas.painted, isEmpty);
  });

  test('a speck shows its picture as big in the scene as its kind is', () {
    // The snow's lump is 0.03 of a scene unit from its middle to its edge.
    final lump = Speck(SpeckKind.snow, () => null);
    expect(
      lump.size * lump.sprite.radius / SpriteSheet.cell,
      closeTo(0.03, 1e-9),
    );
    for (final sprite in ShopSprite.values) {
      final night = SpriteSheet.cellOf(sprite, night: true);
      final day = SpriteSheet.cellOf(sprite, night: false);
      expect(night, lessThan(SpriteSheet.columns));
      expect(day, night + SpriteSheet.columns, reason: 'in the row below');
    }
  });

  testWidgets(
    'the sleigh and shooting stars are behind the shelf and the sign, '
    'the snow and sparks over them',
    (tester) async {
      await tester.pumpWidget(
        ShopApp(
          initialize: () async => throw StateError('no GPU'),
          night: true,
          reduced: true,
          clock: testClock(tester),
        ),
      );
      await tester.pump();
      final view = find.byType(StageView);
      final stage = tester.element(view).read<ShopStage>();
      final layers = [
        for (final widget in tester.widgetList(
          find.descendant(
            of: view,
            matching: find.byWidgetPredicate(
              (widget) => widget is GerakCanvas || widget is Moved,
            ),
          ),
        ))
          switch (widget) {
            GerakCanvas(:final writer) => writer,
            Moved(:final node) => node,
            _ => null,
          },
      ];
      final sky = layers.indexOf(stage.sky);
      final sign = layers.indexOf(stage.product.masthead);
      // Without the 3D view, the veil in its place in the stack stands for it.
      final shelf = layers.indexOf(stage.product.dim);
      final snow = layers.indexOf(stage.snow);
      final sparks = layers.indexOf(stage.sparks);
      expect([sky, sign, shelf, snow, sparks], everyElement(isNonNegative));
      expect([
        sky,
        sign,
        shelf,
        snow,
        sparks,
      ], orderedEquals([sky, sign, shelf, snow, sparks]..sort()));
    },
  );
}
