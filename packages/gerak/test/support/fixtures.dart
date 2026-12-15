import 'dart:math' as math;

import 'package:gerak/gerak.dart';

// Moves for the engine tests only; each carries its start pose and speed unless it says otherwise.

double _read(Pose pose, String name, double otherwise) =>
    pose[name] ?? otherwise;

final class GlideParams {
  final Pose to;
  final double w;
  const GlideParams(this.to, [this.w = 8]);
}

/// A critically damped spring per property of `to`, carrying the start speed; null once settled.
final glide = Move<GlideParams>((t, start, params, _) {
  final w = params.w;
  final s = t / 1000;
  final decay = math.exp(-w * s);
  final Pose pose = {};
  var settled = true;
  for (final MapEntry(key: name, value: target) in params.to.entries) {
    final d0 = _read(start.pose, name, target) - target;
    final v0 = _read(start.speed, name, 0);
    final d = (d0 + (v0 + w * d0) * s) * decay;
    final v = (v0 - w * (v0 + w * d0) * s) * decay;
    pose[name] = target + d;
    if (d.abs() > 0.001 || v.abs() > 0.001) settled = false;
  }
  return t > 0 && settled ? null : pose;
}, name: 'glide');

final class SlideParams {
  final Pose to;
  final double ms;
  const SlideParams(this.to, this.ms);
}

/// A cubic from the start pose and speed to `to` at rest, over `ms`; null after `ms`.
final slide = Move<SlideParams>((t, start, params, _) {
  if (t > params.ms) return null;
  final u = t / params.ms;
  final seconds = params.ms / 1000;
  final u2 = u * u;
  final u3 = u2 * u;
  final h00 = 2 * u3 - 3 * u2 + 1;
  final h10 = u3 - 2 * u2 + u;
  final h01 = -2 * u3 + 3 * u2;
  return {
    for (final MapEntry(key: name, value: target) in params.to.entries)
      name:
          h00 * _read(start.pose, name, target) +
          h10 * seconds * _read(start.speed, name, 0) +
          h01 * target,
  };
}, name: 'slide');

final class TossParams {
  final double vx;
  final double vy;
  final double g;
  final double ms;
  const TossParams({
    required this.vx,
    required this.vy,
    required this.g,
    required this.ms,
  });
}

/// A throw in x and y that sets its own speed and falls under `g`; null after `ms`.
final toss = Move<TossParams>((t, start, params, _) {
  if (t > params.ms) return null;
  final s = t / 1000;
  return {
    'x': _read(start.pose, 'x', 0) + params.vx * s,
    'y': _read(start.pose, 'y', 0) + params.vy * s + 0.5 * params.g * s * s,
  };
}, name: 'toss');

final class ShakeParams {
  final double amp;
  final double period;
  const ShakeParams(this.amp, this.period);
}

/// A sine in x around 0, for an `add` lane; it never ends.
final shake = Move<ShakeParams>(
  (t, _, params, _) => {
    'x': params.amp * math.sin((2 * math.pi * t) / params.period),
  },
  name: 'shake',
);

/// The same pose at every time; it never ends.
final hold = Move<Pose>((_, _, pose, _) => Pose.of(pose), name: 'hold');

/// x moves on from the start pose by `rate` per ms of the run's own time; it never ends.
final tick = Move<double>(
  (t, start, rate, _) => {'x': _read(start.pose, 'x', 0) + rate * t},
  name: 'tick',
);

/// x is the run's time itself, for a run on a value; null once the time passes `until`.
final follow = Move<double>(
  (t, _, until, _) => t > until ? null : {'x': t},
  name: 'follow',
);

final class ShadowParams {
  final Identified target;
  final Pose offset;
  final double ms;
  const ShadowParams(this.target, this.offset, [this.ms = double.infinity]);
}

Pose _shadow(double t, Start start, ShadowParams params, World world) {
  final lead = world.poseOf(params.target, start.at + t);
  return {
    'x': _read(lead, 'x', 0) + _read(params.offset, 'x', 0),
    'y': _read(lead, 'y', 0) + _read(params.offset, 'y', 0),
  };
}

/// Sits on `target`'s pose plus `offset`, in x and y, at every time; it never ends.
final shadow = Move<ShadowParams>(_shadow, name: 'shadow');

/// As `shadow`, then lets go: null after `ms`.
final carry = Move<ShadowParams>(
  (t, start, params, world) =>
      t > params.ms ? null : _shadow(t, start, params, world),
  name: 'carry',
);

/// Opacity from the start pose down to 0 over `ms`; null after `ms`.
final fade = Move<double>((t, start, ms, _) {
  if (t > ms) return null;
  return {'opacity': _read(start.pose, 'opacity', 1) * (1 - t / ms)};
}, name: 'fade');
