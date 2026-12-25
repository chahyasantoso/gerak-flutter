import 'dart:math' as math;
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

  final ui.Image image;

  const SpriteSheet(this.image);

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

/// Something small drawn on the stage's canvas, over the 3D view; each one is its own node.
sealed class Sparkle {
  /// Its picture on the sheet.
  ShopSprite get sprite;
}

/// A star or snowflake thrown out in the canvas's px: from a picked toy, or as an order goes
/// through.
final class Spark extends Sparkle {
  /// Which of the four sparks it is.
  final int tint;

  Spark(this.tint);

  @override
  ShopSprite get sprite => switch (tint % 4) {
    0 => ShopSprite.goldStar,
    1 => ShopSprite.whiteSnowflake,
    2 => ShopSprite.redStar,
    _ => ShopSprite.icySnowflake,
  };
}

/// Where the shelf view shows a point of the 3D scene, and how many px a scene unit is there.
typedef SpeckPlace = ({Offset at, double unitPx});

/// A speck a toy or the tree throws into the 3D scene (see `specks.dart`): drawn on the canvas
/// where the shelf view shows it, from the point it started at plus its pose's `wx`, `wy` and `wz`.
final class Speck extends Sparkle {
  final SpeckKind kind;

  /// Where the shelf view shows a point of the scene, or null when it is out of sight.
  final SpeckPlace? Function(vm.Vector3 world) place;
  final vm.Vector3? Function() _find;
  vm.Vector3? _origin;

  Speck(this.kind, this._find, this.place);

  /// Where in the scene it started: found the first time it is asked, as it first shows, so it
  /// starts from where its node is then.
  vm.Vector3? get origin => _origin ??= _find();

  @override
  ShopSprite get sprite => switch (kind) {
    SpeckKind.snow => ShopSprite.snowLump,
    SpeckKind.smoke => ShopSprite.smoke,
    SpeckKind.flake => ShopSprite.whiteSnowflake,
  };

  /// Its radius in scene units, at size 1.
  double get _radius => switch (kind) {
    SpeckKind.snow => 0.03,
    SpeckKind.smoke => 0.05,
    SpeckKind.flake => 0.05,
  };

  /// Its pose on the canvas when its pose in the scene is [pose]; unseen while it has no start
  /// yet, before it is thrown, or is out of sight.
  Pose _onCanvas(Pose pose) {
    const unseen = {'opacity': 0.0};
    final opacity = pose['opacity'] ?? 1.0;
    if (opacity <= 0) return unseen;
    final origin = this.origin;
    if (origin == null) return unseen;
    final placed = place(
      origin + vm.Vector3(pose['wx'] ?? 0, pose['wy'] ?? 0, pose['wz'] ?? 0),
    );
    if (placed == null) return unseen;
    return {
      'x': placed.at.dx,
      'y': placed.at.dy,
      'scale': _radius * placed.unitPx * (pose['size'] ?? 1) / sprite.radius,
      'opacity': math.min(opacity, 1),
    };
  }
}

/// Hands the [Sparkle]s to one [SpriteWriter]: the sparks as they are, and each speck where the
/// shelf view shows it once the whole frame is written, so the toys stand where it is drawn over
/// or behind them.
final class SparkleWriter extends Writer<Sparkle> {
  final SpriteWriter<Sparkle> canvas;
  final Map<Speck, Pose> _specks = {};

  SparkleWriter(this.canvas);

  @override
  bool get disposed => canvas.disposed;

  @override
  void write(Sparkle node, Pose pose) {
    switch (node) {
      case Spark():
        canvas.write(node, pose);
      case Speck():
        _specks[node] = Pose.of(pose);
    }
  }

  @override
  void cut(Sparkle node) => canvas.cut(node);

  @override
  void detach(Sparkle node, {bool keep = false}) {
    _specks.remove(node);
    canvas.detach(node, keep: keep);
  }

  @override
  void flush() {
    if (disposed) return;
    for (final MapEntry(key: speck, value: pose) in _specks.entries) {
      canvas.write(speck, speck._onCanvas(pose));
    }
    canvas.flush();
  }

  @override
  void dispose() {
    _specks.clear();
    canvas.dispose();
  }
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
