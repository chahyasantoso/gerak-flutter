import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../motion/order_stage.dart';
import '../motion/shop_stage.dart' show Spark;
import 'sky_painter.dart';
import 'sparkle_painter.dart';

/// The four sparks, one for each sparkle colour.
final _sparks = [for (var tint = 0; tint < 4; tint++) Spark(tint)];

final _sackRed = Paint()..color = const Color(0xFFC8322F);
final _sackShade = Paint()..color = const Color(0xFF9E2324);
final _sackShine = Paint()..color = const Color(0x55FFFFFF);
final _tie = Paint()..color = const Color(0xFFFFC93C);
final _tieLine = Paint()
  ..color = const Color(0xFFFFC93C)
  ..style = PaintingStyle.stroke
  ..strokeWidth = 2.4
  ..strokeCap = StrokeCap.round;

final _sackTie = RRect.fromLTRBR(-10, -14, 10, -9, const Radius.circular(2));
final _sackShadowRect = Rect.fromCenter(
  center: const Offset(0, 24),
  width: 44,
  height: 7,
);
final _sackShineRect = Rect.fromCenter(
  center: const Offset(-9, 6),
  width: 8,
  height: 14,
);
final _sackBody = Path()
  ..moveTo(-8, -12)
  ..cubicTo(-30, -8, -28, 22, -10, 24)
  ..lineTo(10, 24)
  ..cubicTo(28, 22, 30, -8, 8, -12)
  ..close();
final _sackTuft = Path()
  ..moveTo(-8, -12)
  ..quadraticBezierTo(-12, -22, -4, -20)
  ..quadraticBezierTo(0, -26, 4, -20)
  ..quadraticBezierTo(12, -22, 8, -12)
  ..close();

final _scratch1 = Paint();
final _scratch2 = Paint();

Paint _fade(Paint base, Paint scratch, double opacity) {
  if (opacity >= 0.999) return base;
  return scratch
    ..color = base.color.withValues(alpha: base.color.a * opacity)
    ..style = base.style
    ..strokeWidth = base.strokeWidth
    ..strokeCap = base.strokeCap;
}

/// Draws a spark as a star or snowflake, the sleigh as at the top of the shop, or the sack of
/// toys: a round red sack tied with gold, its middle at the origin.
void drawOrder(Canvas canvas, OrderThing thing, Pose pose, bool night) {
  final opacity = (pose['opacity'] ?? 1.0).clamp(0.0, 1.0);
  if (opacity <= 0) return;
  switch (thing) {
    case OrderSpark(:final tint):
      drawSparkle(canvas, _sparks[tint % 4], pose, night);
    case OrderSleigh():
      drawSleigh(canvas, night: night, opacity: opacity);
    case OrderSack():
      _drawSack(canvas, opacity);
  }
}

void _drawSack(Canvas canvas, double opacity) {
  final shade = _fade(_sackShade, _scratch1, opacity);
  final tieLine = _fade(_tieLine, _scratch2, opacity);
  canvas
    ..drawOval(_sackShadowRect, shade)
    ..drawPath(_sackBody, _fade(_sackRed, _scratch2, opacity))
    ..drawOval(_sackShineRect, _fade(_sackShine, _scratch2, opacity))
    // The tuft above the neck.
    ..drawPath(_sackTuft, shade)
    // The gold tie and its bow.
    ..drawRRect(_sackTie, _fade(_tie, _scratch1, opacity))
    ..drawLine(const Offset(0, -11), const Offset(-8, -3), tieLine)
    ..drawLine(const Offset(0, -11), const Offset(7, -2), tieLine);
}
