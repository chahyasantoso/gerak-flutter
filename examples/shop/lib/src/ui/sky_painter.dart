import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../motion/shop_stage.dart';

/// The sky's paints in one look.
final class _SkyPaints {
  final Paint flakeHalo, flake, sleighFill, sleighLine, sleighThinLine;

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
         ..strokeCap = StrokeCap.round,
       sleighThinLine = Paint()
         ..color = sleigh
         ..style = PaintingStyle.stroke
         ..strokeWidth = 0.8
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
final _starCore = Paint()..color = const Color(0xFFFFF8E1);
final _starTailPaint = Paint()
  ..strokeWidth = 2.2
  ..strokeCap = StrokeCap.round;

final _sleighBody = RRect.fromLTRBR(-46, -10, -14, 2, const Radius.circular(4));
final _sleighRunner = Path()
  ..moveTo(-50, 6)
  ..lineTo(-10, 6)
  ..quadraticBezierTo(-2, 6, -3, -1);
const _reindeerXs = [14.0, 42.0];

final _scratchFill1 = Paint();
final _scratchFill2 = Paint();
final _scratchStroke1 = Paint();
final _scratchStroke2 = Paint();

Paint _fade(Paint base, Paint scratch, double opacity) {
  if (opacity >= 0.999) return base;
  return scratch
    ..color = base.color.withValues(alpha: base.color.a * opacity)
    ..style = base.style
    ..strokeWidth = base.strokeWidth
    ..strokeCap = base.strokeCap;
}

/// Draws the snow, each flake a soft dot where its way has it at the pose's `t`, the sleigh as a silhouette facing +x, or, at night, a shooting
/// star heading along +x with its tail behind it, as long as its pose's `tail` says, faded by
/// [opacity]. By day the flakes are blue-grey and the sleigh dark, and no shooting star shows.
void drawSky(
  Canvas canvas,
  SkyThing thing,
  Pose pose,
  bool night, {
  double opacity = 1.0,
}) {
  final alpha = ((pose['opacity'] ?? 1.0) * opacity).clamp(0.0, 1.0);
  if (alpha <= 0) return;
  final paints = night ? _night : _day;
  switch (thing) {
    case Snow(:final flakes):
      final t = pose['t'] ?? 0;
      final halo = _fade(paints.flakeHalo, _scratchFill1, alpha);
      final core = _fade(paints.flake, _scratchFill2, alpha);
      for (final flake in flakes) {
        final at = Offset(flake.xAt(t), flake.yAt(t));
        canvas
          ..drawCircle(at, 3.4 * flake.scale, halo)
          ..drawCircle(at, 2.0 * flake.scale, core);
      }
    case Sleigh():
      _drawSleigh(canvas, paints, alpha);
    case ShootingStar():
      if (night) _drawShootingStar(canvas, pose['tail'] ?? 0, alpha);
  }
}

/// How long a shooting star's tail is at its longest, in the sky's px.
const _tailLength = 80.0;

void _drawShootingStar(Canvas canvas, double tail, double opacity) {
  final length = _tailLength * tail;
  if (length > 1) {
    const tailTip = Color(0xCCFFF6D8);
    _starTailPaint.shader = ui.Gradient.linear(
      Offset(-length, 0),
      Offset.zero,
      [
        const Color(0x00FFF6D8),
        opacity >= 0.999
            ? tailTip
            : tailTip.withValues(alpha: tailTip.a * opacity),
      ],
    );
    canvas.drawLine(Offset(-length, 0), Offset.zero, _starTailPaint);
  }
  canvas
    ..drawCircle(Offset.zero, 4.5, _fade(_starHalo, _scratchFill1, opacity))
    ..drawCircle(Offset.zero, 2.2, _fade(_starCore, _scratchFill2, opacity));
}

/// Draws the sleigh, with Santa, his sack and two reindeer, as a silhouette facing +x about the
/// origin: pale gold at [night], dark by day. The sleigh's seat is at about x -30.
void drawSleigh(Canvas canvas, {required bool night, double opacity = 1.0}) {
  final clamped = opacity.clamp(0.0, 1.0);
  if (clamped <= 0) return;
  _drawSleigh(canvas, night ? _night : _day, clamped);
}

void _drawSleigh(Canvas canvas, _SkyPaints paints, double opacity) {
  final fill = _fade(paints.sleighFill, _scratchFill1, opacity);
  final red = _fade(_red, _scratchFill2, opacity);
  final line = _fade(paints.sleighLine, _scratchStroke1, opacity);
  final thinLine = _fade(paints.sleighThinLine, _scratchStroke2, opacity);
  // The sleigh, with Santa and his sack.
  canvas
    ..drawRRect(_sleighBody, fill)
    ..drawPath(_sleighRunner, line)
    ..drawLine(const Offset(-38, 2), const Offset(-38, 6), line)
    ..drawLine(const Offset(-20, 2), const Offset(-20, 6), line)
    ..drawCircle(const Offset(-38, -14), 6, fill)
    ..drawOval(
      Rect.fromCenter(center: const Offset(-24, -13), width: 11, height: 10),
      red,
    )
    ..drawCircle(const Offset(-23, -20), 3.6, fill)
    ..drawLine(const Offset(-15, -6), const Offset(52, -11), thinLine);
  // Two reindeer, the lead one with a red nose.
  for (final x in _reindeerXs) {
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
  canvas.drawCircle(const Offset(57.5, -12), 1.7, red);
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
