import 'dart:math' as math;
import 'dart:ui';

import 'package:gerak_flutter/gerak_flutter.dart' show Pose;

/// How far down a floor that sags by [sag] in its middle is, [off] px to the side of it.
double dipAt(double off, double sag) =>
    sag * math.exp(-math.pow(off / 150, 2).toDouble());

/// The course of a line that can curl, sag and swing, from its pose. It starts at the origin toward
/// +x, since the canvas already stands at the pose's `x`, `y` and `rotate`.
final class LineShape {
  static const _spanSteps = 72;
  static const _tailSteps = 24;

  final double _length;
  final double _turn;
  final double _sag;
  final double _wave;
  final double _span;

  LineShape.of(Pose pose)
    : _length = math.max(0, pose['length'] ?? 0),
      _turn = 2 * math.pi * (pose['curl'] ?? 0),
      _sag = pose['sag'] ?? 0,
      _wave = pose['wave'] ?? 0,
      _span = math.max(1, pose['span'] ?? 1);

  /// The point at [share] of the length.
  Offset at(double share) {
    final along = _length * share;
    final bend = _turn * share;
    final course = _turn.abs() < 1e-4
        ? Offset(along, 0)
        : Offset(math.sin(bend), 1 - math.cos(bend)) * (_length / _turn);
    return course + Offset(0, _aside(along));
  }

  /// How far the line is off its course at [along] px: the dip in its middle, and the swing.
  double _aside(double along) {
    if (along >= _span) return 0;
    final part = along / _span;
    // The floor runs from right to left, so down the screen is to its left.
    final dip = -dipAt((part - .5) * _span, _sag);
    final swing =
        _wave * math.sin(math.pi * part) * math.sin(3 * math.pi * part);
    return dip + swing;
  }

  /// The line from [from], a share of its length, to its end.
  Path after(double from) {
    final first = at(from);
    final path = Path()..moveTo(first.dx, first.dy);
    for (final share in _stops) {
      if (share <= from) continue;
      final point = at(share);
      path.lineTo(point.dx, point.dy);
    }
    return path;
  }

  /// Where the drawn points are: most of them over the span, which swings, and fewer over what
  /// runs on past it.
  Iterable<double> get _stops sync* {
    final knee = _length == 0 ? 1.0 : math.min(1.0, _span / _length);
    for (var i = 1; i <= _spanSteps; i++) {
      yield knee * i / _spanSteps;
    }
    if (knee == 1) return;
    for (var i = 1; i <= _tailSteps; i++) {
      yield knee + (1 - knee) * i / _tailSteps;
    }
  }
}
