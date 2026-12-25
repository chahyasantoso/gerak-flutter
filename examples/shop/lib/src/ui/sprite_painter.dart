import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../motion/sprites.dart';

Paint _line(Color colour) => Paint()
  ..color = colour
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1.8
  ..strokeCap = StrokeCap.round;

/// Draws every sprite once, in both looks, onto the sheet the shop's sprites are parts of.
SpriteSheet drawSpriteSheet() {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(SpriteSheet.scale);
  for (final sprite in ShopSprite.values) {
    for (final night in const [true, false]) {
      final middle = SpriteSheet.middleOf(sprite, night: night);
      canvas
        ..save()
        ..translate(middle.dx, middle.dy);
      _drawSprite(canvas, sprite, night: night);
      canvas.restore();
    }
  }
  final picture = recorder.endRecording();
  const side = SpriteSheet.cell * SpriteSheet.scale;
  final image = picture.toImageSync(
    (SpriteSheet.columns * side).round(),
    (SpriteSheet.rows * side).round(),
  );
  picture.dispose();
  return SpriteSheet(image);
}

/// Draws [sprite] about the origin, [ShopSprite.radius] px from its middle to its edge. By day the
/// snowflakes are blue and the smoke greyer, so they show against the pale sky, and a flake of the
/// falling snow has a blue-grey rim.
void _drawSprite(Canvas canvas, ShopSprite sprite, {required bool night}) {
  final r = sprite.radius;
  switch (sprite) {
    case ShopSprite.goldStar:
      canvas.drawPath(_star(r), Paint()..color = const Color(0xFFFFC93C));
    case ShopSprite.redStar:
      canvas.drawPath(_star(r), Paint()..color = const Color(0xFFFF5A5F));
    case ShopSprite.whiteSnowflake:
      canvas.drawPath(
        _snowflake(r),
        _line(night ? const Color(0xFFFFFFFF) : const Color(0xFF7FAAD6)),
      );
    case ShopSprite.icySnowflake:
      canvas.drawPath(
        _snowflake(r),
        _line(night ? const Color(0xFFBFE6FF) : const Color(0xFF4F86C0)),
      );
    case ShopSprite.snowLump:
      canvas
        ..drawCircle(
          Offset(0, r * 0.25),
          r,
          Paint()..color = const Color(0xFFC9D8EA),
        )
        ..drawCircle(Offset.zero, r, Paint()..color = const Color(0xFFF7FAFF));
    case ShopSprite.smoke:
      final base = night ? const Color(0xCCF2F2F4) : const Color(0xC8D0D6E0);
      final halo = Paint()..color = base.withValues(alpha: base.a * 0.35);
      final core = Paint()..color = base.withValues(alpha: base.a * 0.75);
      final side = Offset(r * 0.5, -r * 0.3);
      canvas
        ..drawCircle(Offset.zero, r * 1.3, halo)
        ..drawCircle(side, r * 0.91, halo)
        ..drawCircle(Offset.zero, r * 0.85, core)
        ..drawCircle(side, r * 0.595, core);
    case ShopSprite.skyFlake:
      canvas
        ..drawCircle(
          Offset.zero,
          r,
          Paint()
            ..color = night ? const Color(0x44FFFFFF) : const Color(0x667C94B0),
        )
        ..drawCircle(
          Offset.zero,
          r * 2.0 / 3.4,
          Paint()
            ..color = night ? const Color(0xEEFFFFFF) : const Color(0xFFFFFFFF),
        );
  }
}

/// A five-pointed star about the origin, its points [r] from it.
Path _star(double r) {
  final path = Path();
  for (var n = 0; n < 10; n++) {
    final out = n.isEven ? r : r * 0.425;
    final a = n * math.pi / 5;
    final point = Offset(out * math.sin(a), -out * math.cos(a));
    n == 0 ? path.moveTo(point.dx, point.dy) : path.lineTo(point.dx, point.dy);
  }
  return path..close();
}

/// A six-armed snowflake about the origin, each arm [r] long and forked near its end.
Path _snowflake(double r) {
  final path = Path();
  for (var n = 0; n < 6; n++) {
    final a = n * math.pi / 3;
    final dir = Offset(math.sin(a), -math.cos(a)) * (r / 8);
    final side = Offset(-dir.dy, dir.dx);
    final tip = dir * 8;
    final fork = dir * 5;
    path
      ..moveTo(0, 0)
      ..lineTo(tip.dx, tip.dy);
    for (final way in [side, -side]) {
      final end = fork + dir * 2 + way * 2.2;
      path
        ..moveTo(fork.dx, fork.dy)
        ..lineTo(end.dx, end.dy);
    }
  }
  return path;
}
