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

/// Draws a spark as a star or snowflake, the sleigh as at the top of the shop, or the sack of
/// toys: a round red sack tied with gold, its middle at the origin.
void drawOrder(Canvas canvas, OrderThing thing, Pose pose, bool night) {
  switch (thing) {
    case OrderSpark(:final tint):
      drawSparkle(canvas, _sparks[tint % 4], pose, night);
    case OrderSleigh():
      drawSleigh(canvas, night: night);
    case OrderSack():
      _drawSack(canvas);
  }
}

void _drawSack(Canvas canvas) {
  // The body, bulging at the bottom, gathered at the neck.
  final body = Path()
    ..moveTo(-8, -12)
    ..cubicTo(-30, -8, -28, 22, -10, 24)
    ..lineTo(10, 24)
    ..cubicTo(28, 22, 30, -8, 8, -12)
    ..close();
  canvas
    ..drawOval(
      Rect.fromCenter(center: const Offset(0, 24), width: 44, height: 7),
      _sackShade,
    )
    ..drawPath(body, _sackRed)
    ..drawOval(
      Rect.fromCenter(center: const Offset(-9, 6), width: 8, height: 14),
      _sackShine,
    )
    // The tuft above the neck.
    ..drawPath(
      Path()
        ..moveTo(-8, -12)
        ..quadraticBezierTo(-12, -22, -4, -20)
        ..quadraticBezierTo(0, -26, 4, -20)
        ..quadraticBezierTo(12, -22, 8, -12)
        ..close(),
      _sackShade,
    )
    // The gold tie and its bow.
    ..drawRRect(
      RRect.fromLTRBR(-10, -14, 10, -9, const Radius.circular(2)),
      _tie,
    )
    ..drawLine(const Offset(0, -11), const Offset(-8, -3), _tieLine)
    ..drawLine(const Offset(0, -11), const Offset(7, -2), _tieLine);
}
