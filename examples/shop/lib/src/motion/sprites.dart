import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:vector_math/vector_math.dart' as vm;

import 'sky.dart' show FlakeWay;
import 'specks.dart' show SpeckKind;

/// The small pictures the shop draws many of at once, each a cell of its [SpriteSheet].
enum ShopSprite {
  goldStar(radius: 8, reach: 10),
  redStar(radius: 8, reach: 10),
  whiteSnowflake(radius: 8, reach: 10),
  icySnowflake(radius: 8, reach: 10),
  snowLump(radius: 5, reach: 7),
  smoke(radius: 14, reach: 21),

  /// A flake of the falling snow, a soft dot.
  skyFlake(radius: 3.4, reach: 4.5);

  /// How big it is drawn on the sheet, in logical px from its middle.
  final double radius;

  /// How far from its middle its cell shows, in logical px: all of it, and a clear edge.
  final double reach;

  const ShopSprite({required this.radius, required this.reach});
}

/// One image with every [ShopSprite] in both looks: a column for each, the night's row above the
/// day's.
final class SpriteSheet {
  /// How wide and tall each cell is, in logical px.
  static const cell = 44.0;

  /// How many of the image's pixels make one logical px.
  static const scale = 3.0;

  /// How many cells it has across and down.
  static final columns = ShopSprite.values.length;
  static const rows = 2;

  final ui.Image image;

  const SpriteSheet(this.image);

  /// Which cell shows [sprite], counted along each row.
  static int cellOf(ShopSprite sprite, {required bool night}) =>
      sprite.index + (night ? 0 : columns);

  /// Where the middle of [sprite]'s cell is on the sheet, in logical px.
  static Offset middleOf(ShopSprite sprite, {required bool night}) =>
      Offset((sprite.index + 0.5) * cell, (night ? 0.5 : 1.5) * cell);

  /// The part of [image], in its pixels, that shows [sprite].
  Rect rectOf(ShopSprite sprite, {required bool night}) => Rect.fromCircle(
    center: middleOf(sprite, night: night) * scale,
    radius: sprite.reach * scale,
  );

  void dispose() => image.dispose();
}

/// A star or snowflake thrown out on a canvas, in its px: from a picked toy, or as an order goes
/// through.
final class Spark {
  /// Which of the four sparks it is.
  final int tint;

  Spark(this.tint);

  ShopSprite get sprite => switch (tint % 4) {
    0 => ShopSprite.goldStar,
    1 => ShopSprite.whiteSnowflake,
    2 => ShopSprite.redStar,
    _ => ShopSprite.icySnowflake,
  };
}

/// A speck a toy or the tree throws into the 3D scene (see `specks.dart`).
final class Speck {
  final SpeckKind kind;

  /// Where in the scene it starts, or null while that is not known: before the models are loaded.
  final vm.Vector3? Function() start;

  Speck(this.kind, this.start);

  ShopSprite get sprite => switch (kind) {
    SpeckKind.snow => ShopSprite.snowLump,
    SpeckKind.smoke => ShopSprite.smoke,
    SpeckKind.flake => ShopSprite.whiteSnowflake,
  };

  /// How wide and tall its cell of the sheet is in the scene, in scene units.
  double get size => _radius / sprite.radius * SpriteSheet.cell;

  double get _radius => switch (kind) {
    SpeckKind.snow => 0.03,
    SpeckKind.smoke => 0.05,
    SpeckKind.flake => 0.05,
  };
}

/// The falling snow, one node for all of it: each flake is where its way has it at the pose's `t`
/// (see `sky.dart`).
final class Snow {
  /// Each flake's way down the sky.
  final List<FlakeWay> flakes;

  const Snow(this.flakes);
}

/// Hands the [Snow]'s flakes to one [SpriteWriter]: the engine moves one node, and the canvas draws
/// every flake in one call.
final class SnowWriter extends Writer<Snow> {
  final SpriteWriter<FlakeWay> canvas;

  /// How much of the snow shows now, from 0 to 1; call [fade] when it changes.
  final double Function() opacity;

  Snow? _snow;
  double _t = 0;

  SnowWriter(this.canvas, {required this.opacity});

  @override
  bool get disposed => canvas.disposed;

  @override
  void write(Snow node, Pose pose) {
    _snow = node;
    _t = pose['t'] ?? 0;
    _placeFlakes();
  }

  /// Shows the snow as faded as [opacity] says now.
  void fade() {
    if (disposed) return;
    _placeFlakes();
    canvas.flush();
  }

  void _placeFlakes() {
    final opacity = this.opacity();
    for (final flake in _snow?.flakes ?? const <FlakeWay>[]) {
      canvas.write(flake, {
        'x': flake.xAt(_t),
        'y': flake.yAt(_t),
        'scale': flake.scale,
        'opacity': opacity,
      });
    }
  }

  @override
  void detach(Snow node, {bool keep = false}) {
    if (!identical(node, _snow)) return;
    _snow = null;
    for (final flake in node.flakes) {
      canvas.detach(flake, keep: keep);
    }
  }

  @override
  void flush() => canvas.flush();

  @override
  void dispose() {
    _snow = null;
    canvas.dispose();
  }
}
