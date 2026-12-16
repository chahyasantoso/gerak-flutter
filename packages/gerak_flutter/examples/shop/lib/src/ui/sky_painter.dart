import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../motion/shop_stage.dart';

final _flakeHalo = Paint()..color = const Color(0x44FFFFFF);
final _flake = Paint()..color = const Color(0xEEFFFFFF);
final _sleighFill = Paint()..color = const Color(0xFFFFE6A8);
final _sleighLine = Paint()
  ..color = const Color(0xFFFFE6A8)
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1.6
  ..strokeCap = StrokeCap.round;
final _red = Paint()..color = const Color(0xFFE0453C);

/// Draws a snowflake as a soft dot, or the sleigh as a pale gold silhouette facing +x.
void drawSky(Canvas canvas, SkyThing thing, Pose pose) {
  switch (thing) {
    case Flake():
      canvas
        ..drawCircle(Offset.zero, 3.4, _flakeHalo)
        ..drawCircle(Offset.zero, 2.0, _flake);
    case Sleigh():
      _drawSleigh(canvas);
  }
}

void _drawSleigh(Canvas canvas) {
  // The sleigh, with Santa and his sack.
  canvas
    ..drawRRect(
      RRect.fromLTRBR(-46, -10, -14, 2, const Radius.circular(4)),
      _sleighFill,
    )
    ..drawPath(
      Path()
        ..moveTo(-50, 6)
        ..lineTo(-10, 6)
        ..quadraticBezierTo(-2, 6, -3, -1),
      _sleighLine,
    )
    ..drawLine(const Offset(-38, 2), const Offset(-38, 6), _sleighLine)
    ..drawLine(const Offset(-20, 2), const Offset(-20, 6), _sleighLine)
    ..drawCircle(const Offset(-38, -14), 6, _sleighFill)
    ..drawOval(Rect.fromCenter(center: const Offset(-24, -13), width: 11, height: 10), _red)
    ..drawCircle(const Offset(-23, -20), 3.6, _sleighFill)
    ..drawLine(const Offset(-15, -6), const Offset(52, -11), _sleighLine..strokeWidth = 0.8);
  _sleighLine.strokeWidth = 1.6;
  // Two reindeer, the lead one with a red nose.
  for (final x in [14.0, 42.0]) {
    canvas
      ..drawOval(Rect.fromCenter(center: Offset(x, -2), width: 18, height: 8), _sleighFill)
      ..drawLine(Offset(x + 6, -4), Offset(x + 10, -11), _sleighLine)
      ..drawOval(Rect.fromCenter(center: Offset(x + 12, -12), width: 7, height: 4.5), _sleighFill)
      ..drawLine(Offset(x + 10, -14), Offset(x + 8, -20), _sleighLine)
      ..drawLine(Offset(x + 9, -18), Offset(x + 5, -20), _sleighLine)
      ..drawLine(Offset(x - 6, 1), Offset(x - 11, 8), _sleighLine)
      ..drawLine(Offset(x - 3, 1), Offset(x - 1, 8), _sleighLine)
      ..drawLine(Offset(x + 4, 1), Offset(x + 9, 7), _sleighLine)
      ..drawLine(Offset(x + 7, 0), Offset(x + 13, 4), _sleighLine);
  }
  canvas.drawCircle(const Offset(57.5, -12), 1.7, _red);
}

/// The moon over the shelf, with a soft glow round it.
class MoonPainter extends CustomPainter {
  const MoonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas
      ..drawCircle(c, r, Paint()..color = const Color(0x22FFF3D1))
      ..drawCircle(c, r * 0.72, Paint()..color = const Color(0x33FFF3D1))
      ..drawCircle(c, r * 0.5, Paint()..color = const Color(0xFFFFF3D1));
  }

  @override
  bool shouldRepaint(MoonPainter oldDelegate) => false;
}
