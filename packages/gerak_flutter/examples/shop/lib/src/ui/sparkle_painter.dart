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
final _smoke = Paint()
  ..color = const Color(0xCCF2F2F4)
  ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
final _daySmoke = Paint()
  ..color = const Color(0xC8D0D6E0)
  ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);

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
  switch (sparkle) {
    case Spark(:final tint):
      canvas.drawPath(
        switch (tint % 4) {
          0 || 2 => _star,
          _ => _snowflake,
        },
        switch (tint % 4) {
          0 => _gold,
          1 => night ? _white : _dayWhite,
          2 => _red,
          _ => night ? _ice : _dayIce,
        },
      );
    case Speck():
      _drawSpeck(canvas, sparkle, pose, night);
  }
}

void _drawSpeck(Canvas canvas, Speck speck, Pose pose, bool night) {
  // A speck not thrown yet is unseen, and has no start to find yet.
  if ((pose['opacity'] ?? 1) <= 0) return;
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
        ..drawCircle(Offset(0, radius * 0.25), radius, _snowShade)
        ..drawCircle(Offset.zero, radius, _snow);
    case SpeckKind.smoke:
      final smoke = night ? _smoke : _daySmoke;
      canvas
        ..drawCircle(Offset.zero, radius, smoke)
        ..drawCircle(Offset(radius * 0.5, -radius * 0.3), radius * 0.7, smoke);
    case SpeckKind.flake:
      canvas
        ..scale(radius / 8)
        ..drawPath(_snowflake, night ? _white : _dayWhite);
  }
}
