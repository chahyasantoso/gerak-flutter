import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

/// How far a band goes on past its anchor, so its end is off the screen in any window.
const _beyond = 3000.0;

/// Parameters for [tether].
final class TetherParams {
  /// What the band hangs on; its `x` and `y` are read every frame.
  final Identified target;

  /// Where the other end is fixed.
  final double anchorX;
  final double anchorY;

  /// How far below the target's middle the band meets it.
  final double offset;

  /// How thick the band is when it is [slack] px long.
  final double width;
  final double slack;

  /// How long the band takes to catch the target, in ms.
  final double ms;

  const TetherParams({
    required this.target,
    required this.anchorX,
    required this.anchorY,
    required this.width,
    required this.slack,
    this.offset = 0,
    this.ms = 420,
  });
}

/// Ties a line between a moving target and a fixed anchor, from wherever the line is, and keeps it
/// tied. The band gets thinner as it stretches. Never ends.
final tether = Move<TetherParams>((t, start, params, world) {
  final target = world.poseOf(params.target, start.at + t);
  final x = target['x'] ?? 0;
  final y = (target['y'] ?? 0) + params.offset;
  final dx = params.anchorX - x;
  final dy = params.anchorY - y;
  final span = math.sqrt(dx * dx + dy * dy);
  final from = start.pose;
  final share = Eases.cubicInOut(clamp(t / params.ms, 0, 1));
  final heading = shortestTarget(
    from['rotate'] ?? 0,
    math.atan2(dy, dx) * 180 / math.pi,
    360,
  );
  double caught(String key, double goal) =>
      share == 1 ? goal : mix(from[key] ?? 0, goal, share);
  return {
    'x': caught('x', x),
    'y': caught('y', y),
    'rotate': caught('rotate', heading),
    'length': caught('length', span + _beyond),
    'span': caught('span', span),
    'width': caught(
      'width',
      params.width * math.sqrt(params.slack / math.max(span, 1)),
    ),
  };
}, name: 'tether');
