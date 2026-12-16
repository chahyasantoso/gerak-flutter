import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../motion/shop_stage.dart';

final _gold = Paint()..color = const Color(0xFFFFC93C);
final _red = Paint()..color = const Color(0xFFFF5A5F);
Paint _flakeLine(Color colour) => Paint()
  ..color = colour
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1.8
  ..strokeCap = StrokeCap.round;
final _white = _flakeLine(const Color(0xFFFFFFFF));
final _ice = _flakeLine(const Color(0xFFBFE6FF));

/// A five-pointed star, 16 px across, centred on the origin.
final _star = () {
  final path = Path();
  for (var n = 0; n < 10; n++) {
    final r = n.isEven ? 8.0 : 3.4;
    final a = n * math.pi / 5;
    final point = Offset(r * math.sin(a), -r * math.cos(a));
    n == 0 ? path.moveTo(point.dx, point.dy) : path.lineTo(point.dx, point.dy);
  }
  return path..close();
}();

/// A six-armed snowflake, 16 px across, centred on the origin.
final _snowflake = () {
  final path = Path();
  for (var n = 0; n < 6; n++) {
    final a = n * math.pi / 3;
    final dir = Offset(math.sin(a), -math.cos(a));
    final side = Offset(-dir.dy, dir.dx);
    final tip = dir * 8;
    final fork = dir * 5;
    path
      ..moveTo(0, 0)
      ..lineTo(tip.dx, tip.dy)
      ..moveTo(fork.dx, fork.dy)
      ..lineTo((fork + dir * 2 + side * 2.2).dx, (fork + dir * 2 + side * 2.2).dy)
      ..moveTo(fork.dx, fork.dy)
      ..lineTo((fork + dir * 2 - side * 2.2).dx, (fork + dir * 2 - side * 2.2).dy);
  }
  return path;
}();

/// Draws one sparkle thrown from a picked toy: a gold or red star, or a white or icy snowflake.
void drawSparkle(Canvas canvas, Sparkle sparkle, Pose pose) => switch (sparkle.tint % 4) {
  0 => canvas.drawPath(_star, _gold),
  1 => canvas.drawPath(_snowflake, _white),
  2 => canvas.drawPath(_star, _red),
  _ => canvas.drawPath(_snowflake, _ice),
};
