import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../motion/shop_stage.dart';

/// The sky's paints in one look.
final class _SkyPaints {
  final Paint flakeHalo, flake, sleighFill, sleighLine;

  _SkyPaints({
    required Color flakeHalo,
    required Color flake,
    required Color sleigh,
  }) : flakeHalo = Paint()..color = flakeHalo,
       flake = Paint()..color = flake,
       sleighFill = Paint()..color = sleigh,
       sleighLine = Paint()
         ..color = sleigh
         ..style = PaintingStyle.stroke
         ..strokeWidth = 1.6
         ..strokeCap = StrokeCap.round;
}

/// At night: white flakes and a pale gold sleigh against the dark.
final _night = _SkyPaints(
  flakeHalo: const Color(0x44FFFFFF),
  flake: const Color(0xEEFFFFFF),
  sleigh: const Color(0xFFFFE6A8),
);

/// By day: white flakes in a blue-grey rim, so they show against the pale sky, and the sleigh a
/// dark silhouette.
final _day = _SkyPaints(
  flakeHalo: const Color(0x667C94B0),
  flake: const Color(0xFFFFFFFF),
  sleigh: const Color(0xFF3D4A63),
);

final _red = Paint()..color = const Color(0xFFE0453C);
final _starHalo = Paint()..color = const Color(0x44FFFFFF);

/// Draws a snowflake as a soft dot, the sleigh as a silhouette facing +x, or, at night, a shooting
/// star heading along +x with its tail behind it, as long as its pose's `tail` says. By day the
/// flakes are blue-grey and the sleigh dark, and no shooting star shows.
void drawSky(Canvas canvas, SkyThing thing, Pose pose, bool night) {
  final paints = night ? _night : _day;
  switch (thing) {
    case Flake():
      canvas
        ..drawCircle(Offset.zero, 3.4, paints.flakeHalo)
        ..drawCircle(Offset.zero, 2.0, paints.flake);
    case Sleigh():
      _drawSleigh(canvas, paints);
    case ShootingStar():
      if (night) _drawShootingStar(canvas, pose['tail'] ?? 0);
  }
}

/// How long a shooting star's tail is at its longest, in the sky's px.
const _tailLength = 80.0;

void _drawShootingStar(Canvas canvas, double tail) {
  final length = _tailLength * tail;
  if (length > 1) {
    canvas.drawLine(
      Offset(-length, 0),
      Offset.zero,
      Paint()
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(Offset(-length, 0), Offset.zero, const [
          Color(0x00FFF6D8),
          Color(0xCCFFF6D8),
        ]),
    );
  }
  canvas
    ..drawCircle(Offset.zero, 4.5, _starHalo)
    ..drawCircle(Offset.zero, 2.2, Paint()..color = const Color(0xFFFFF8E1));
}

/// Draws the sleigh, with Santa, his sack and two reindeer, as a silhouette facing +x about the
/// origin: pale gold at [night], dark by day. The sleigh's seat is at about x -30.
void drawSleigh(Canvas canvas, {required bool night}) =>
    _drawSleigh(canvas, night ? _night : _day);

void _drawSleigh(Canvas canvas, _SkyPaints paints) {
  final _SkyPaints(sleighFill: fill, sleighLine: line) = paints;
  // The sleigh, with Santa and his sack.
  canvas
    ..drawRRect(
      RRect.fromLTRBR(-46, -10, -14, 2, const Radius.circular(4)),
      fill,
    )
    ..drawPath(
      Path()
        ..moveTo(-50, 6)
        ..lineTo(-10, 6)
        ..quadraticBezierTo(-2, 6, -3, -1),
      line,
    )
    ..drawLine(const Offset(-38, 2), const Offset(-38, 6), line)
    ..drawLine(const Offset(-20, 2), const Offset(-20, 6), line)
    ..drawCircle(const Offset(-38, -14), 6, fill)
    ..drawOval(
      Rect.fromCenter(center: const Offset(-24, -13), width: 11, height: 10),
      _red,
    )
    ..drawCircle(const Offset(-23, -20), 3.6, fill)
    ..drawLine(
      const Offset(-15, -6),
      const Offset(52, -11),
      line..strokeWidth = 0.8,
    );
  line.strokeWidth = 1.6;
  // Two reindeer, the lead one with a red nose.
  for (final x in [14.0, 42.0]) {
    canvas
      ..drawOval(
        Rect.fromCenter(center: Offset(x, -2), width: 18, height: 8),
        fill,
      )
      ..drawLine(Offset(x + 6, -4), Offset(x + 10, -11), line)
      ..drawOval(
        Rect.fromCenter(center: Offset(x + 12, -12), width: 7, height: 4.5),
        fill,
      )
      ..drawLine(Offset(x + 10, -14), Offset(x + 8, -20), line)
      ..drawLine(Offset(x + 9, -18), Offset(x + 5, -20), line)
      ..drawLine(Offset(x - 6, 1), Offset(x - 11, 8), line)
      ..drawLine(Offset(x - 3, 1), Offset(x - 1, 8), line)
      ..drawLine(Offset(x + 4, 1), Offset(x + 9, 7), line)
      ..drawLine(Offset(x + 7, 0), Offset(x + 13, 4), line);
  }
  canvas.drawCircle(const Offset(57.5, -12), 1.7, _red);
}

/// The moon over the shelf at night, or by day the low winter sun, each with a soft glow round it.
class SkyLightPainter extends CustomPainter {
  /// The moon when true, the sun when false.
  final bool night;

  const SkyLightPainter({required this.night});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    if (night) {
      canvas
        ..drawCircle(c, r, Paint()..color = const Color(0x22FFF3D1))
        ..drawCircle(c, r * 0.72, Paint()..color = const Color(0x33FFF3D1))
        ..drawCircle(c, r * 0.5, Paint()..color = const Color(0xFFFFF3D1));
      return;
    }
    // The winter sun: low and pale, its glow wide and warm.
    canvas
      ..drawCircle(
        c,
        r * 1.25,
        Paint()
          ..shader = RadialGradient(
            colors: const [Color(0x66FFF1C9), Color(0x00FFF1C9)],
          ).createShader(Rect.fromCircle(center: c, radius: r * 1.25)),
      )
      ..drawCircle(c, r * 0.66, Paint()..color = const Color(0x55FFF4D6))
      ..drawCircle(c, r * 0.46, Paint()..color = const Color(0xFFFFF2C4));
  }

  @override
  bool shouldRepaint(SkyLightPainter oldDelegate) => oldDelegate.night != night;
}
