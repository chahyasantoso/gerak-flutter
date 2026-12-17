import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../motion/shop_stage.dart';
import '../motion/specks.dart';

final _gold = Paint()..color = const Color(0xFFFFC93C);
final _red = Paint()..color = const Color(0xFFFF5A5F);
Paint _flakeLine(Color colour) => Paint()
  ..color = colour
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1.8
  ..strokeCap = StrokeCap.round;
final _white = _flakeLine(const Color(0xFFFFFFFF));
final _ice = _flakeLine(const Color(0xFFBFE6FF));
// By day white flakes would vanish against the pale sky, so they are blue.
final _dayWhite = _flakeLine(const Color(0xFF7FAAD6));
final _dayIce = _flakeLine(const Color(0xFF4F86C0));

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
      ..lineTo(
        (fork + dir * 2 + side * 2.2).dx,
        (fork + dir * 2 + side * 2.2).dy,
      )
      ..moveTo(fork.dx, fork.dy)
      ..lineTo(
        (fork + dir * 2 - side * 2.2).dx,
        (fork + dir * 2 - side * 2.2).dy,
      );
  }
  return path;
}();

final _snow = Paint()..color = const Color(0xFFF7FAFF);
final _snowShade = Paint()..color = const Color(0xFFC9D8EA);
const _smokeColor = Color(0xCCF2F2F4);
const _daySmokeColor = Color(0xC8D0D6E0);

final _scratchPaint = Paint();
final _scratchPaint2 = Paint();

Paint _fade(Paint base, Paint scratch, double opacity) {
  if (opacity >= 0.999) return base;
  return scratch
    ..color = base.color.withValues(alpha: base.color.a * opacity)
    ..style = base.style
    ..strokeWidth = base.strokeWidth
    ..strokeCap = base.strokeCap;
}

/// Each speck's radius in scene units, at size 1.
const _speckRadius = {
  SpeckKind.snow: 0.03,
  SpeckKind.smoke: 0.05,
  SpeckKind.flake: 0.05,
};

/// Draws one sparkle: a gold or red star or a white or icy snowflake thrown from a picked toy, or
/// a speck where the shelf view shows it. By day the snowflakes are blue and the smoke greyer, so
/// they show against the pale sky.
void drawSparkle(Canvas canvas, Sparkle sparkle, Pose pose, bool night) {
  final opacity = (pose['opacity'] ?? 1.0).clamp(0.0, 1.0);
  if (opacity <= 0) return;
  switch (sparkle) {
    case Spark(:final tint):
      canvas.drawPath(
        switch (tint % 4) {
          0 || 2 => _star,
          _ => _snowflake,
        },
        _fade(
          switch (tint % 4) {
            0 => _gold,
            1 => night ? _white : _dayWhite,
            2 => _red,
            _ => night ? _ice : _dayIce,
          },
          _scratchPaint,
          opacity,
        ),
      );
    case Speck():
      _drawSpeck(canvas, sparkle, pose, night, opacity);
  }
}

void _drawSpeck(
  Canvas canvas,
  Speck speck,
  Pose pose,
  bool night,
  double opacity,
) {
  // A speck not thrown yet is unseen, and has no start to find yet.
  final origin = speck.origin;
  if (origin == null) return;
  final placed = speck.place(
    origin + vm.Vector3(pose['wx'] ?? 0, pose['wy'] ?? 0, pose['wz'] ?? 0),
  );
  if (placed == null) return;
  final radius =
      _speckRadius[speck.kind]! * placed.unitPx * (pose['size'] ?? 1);
  canvas.translate(placed.at.dx, placed.at.dy);
  switch (speck.kind) {
    case SpeckKind.snow:
      canvas
        ..drawCircle(
          Offset(0, radius * 0.25),
          radius,
          _fade(_snowShade, _scratchPaint, opacity),
        )
        ..drawCircle(
          Offset.zero,
          radius,
          _fade(_snow, _scratchPaint2, opacity),
        );
    case SpeckKind.smoke:
      final base = night ? _smokeColor : _daySmokeColor;
      final halo = _scratchPaint
        ..color = base.withValues(alpha: base.a * 0.35 * opacity);
      final core = _scratchPaint2
        ..color = base.withValues(alpha: base.a * 0.75 * opacity);
      final side = Offset(radius * 0.5, -radius * 0.3);
      final sideRadius = radius * 0.7;
      canvas
        ..drawCircle(Offset.zero, radius * 1.3, halo)
        ..drawCircle(side, sideRadius * 1.3, halo)
        ..drawCircle(Offset.zero, radius * 0.85, core)
        ..drawCircle(side, sideRadius * 0.85, core);
    case SpeckKind.flake:
      canvas
        ..scale(radius / 8)
        ..drawPath(
          _snowflake,
          _fade(night ? _white : _dayWhite, _scratchPaint, opacity),
        );
  }
}
