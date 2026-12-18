import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'idle.dart';

/// Each ring's centre above the floor at rest, from 'ring 0' (the biggest, at the bottom) up, and
/// the cap's; tool/blender/rings.py stacks them so.
const ringHeights = [0.272, 0.469, 0.655, 0.829, 0.991];
const capHeight = 1.231;

/// How high a ring's centre must be to clear the post's top.
const _clearPost = 1.42;

/// The circle the rings fly round the post on while they are off it: its radius and its height.
const _orbitRadius = 0.82, _orbitHeight = 1.05;

/// How fast the rings go round, in degrees per second.
const _orbitSpeed = 110.0;

/// How long the hop takes, in ms.
const ringsHopMs = 5200.0;

/// Parameters for [ringFlight]: one ring's trip off the post and back, in the run's own ms.
final class RingFlightParams {
  /// Its centre's height at rest.
  final double rest;

  /// Where on the circle round the post it flies to, in degrees round from the front.
  final double slot;

  /// When it rises off the post, and when it starts back.
  final double leaves, returns;

  /// Which way it flips as it flies out: 1 or -1.
  final double flip;

  const RingFlightParams({
    required this.rest,
    required this.slot,
    required this.leaves,
    required this.returns,
    required this.flip,
  });
}

const _rise = 300.0, _out = 380.0, _in = 340.0, _drop = 240.0, _squash = 260.0;

/// One ring's trip: it rises clear of the post, flies out to its place on a circle round the post,
/// flipping over once, and goes round with the others; then it flies back over the post, flipping
/// back, drops down it and squashes as it lands. Its pose is `x`, `y`, `z` from rest, `rotate`
/// and `scaleY`.
final ringFlight = Move<RingFlightParams>((t, _, p, _) {
  final end = p.returns + _in + _drop + _squash;
  if (t > end) return null;
  final clear = _clearPost - p.rest;
  ({double x, double y, double z}) orbit(double at) {
    final angle = (p.slot + _orbitSpeed * at / 1000) * math.pi / 180;
    return (
      x: _orbitRadius * math.sin(angle),
      // Each ring bobs a little, out of step with the next.
      y: _orbitHeight - p.rest + 0.03 * math.sin(at / 260 + p.slot),
      z: -_orbitRadius * math.cos(angle),
    );
  }

  double mix(double a, double b, double u) => a + (b - a) * u;
  if (t < p.leaves) return {'x': 0, 'y': 0, 'z': 0, 'rotate': 0, 'scaleY': 1};
  if (t < p.leaves + _rise) {
    final u = Eases.quadOut((t - p.leaves) / _rise);
    return {'x': 0, 'y': clear * u, 'z': 0, 'rotate': 0, 'scaleY': 1};
  }
  if (t < p.leaves + _rise + _out) {
    final u = Eases.cubicInOut((t - p.leaves - _rise) / _out);
    final there = orbit(t);
    return {
      'x': there.x * u,
      'y': mix(clear, there.y, u),
      'z': there.z * u,
      'rotate': 360 * p.flip * u,
      'scaleY': 1,
    };
  }
  if (t < p.returns) {
    final there = orbit(t);
    return {
      'x': there.x,
      'y': there.y,
      'z': there.z,
      'rotate': 360 * p.flip,
      'scaleY': 1,
    };
  }
  if (t < p.returns + _in) {
    final u = Eases.cubicInOut((t - p.returns) / _in);
    final there = orbit(t);
    return {
      'x': there.x * (1 - u),
      'y': mix(there.y, clear, u),
      'z': there.z * (1 - u),
      'rotate': 360 * p.flip * (1 - u),
      'scaleY': 1,
    };
  }
  if (t < p.returns + _in + _drop) {
    final u = Eases.quadIn((t - p.returns - _in) / _drop);
    return {'x': 0, 'y': clear * (1 - u), 'z': 0, 'rotate': 0, 'scaleY': 1};
  }
  // It lands and squashes: down to 0.78 and back, a half sine.
  final u = (t - p.returns - _in - _drop) / _squash;
  return {
    'x': 0,
    'y': 0,
    'z': 0,
    'rotate': 0,
    'scaleY': 1 - 0.22 * math.sin(math.pi * u),
  };
}, name: 'ringFlight');

/// The rings' hop, for `dart run gerak_flutter:check`: see [ringsHopWith].
MotionInputs ringsHop<N>(MotionScene<N> scene) => ringsHopWith(scene);

/// The Stacking Rings jump off and stack themselves again. The cap pops up first and hangs over
/// the post; the rings leave it from the top down, each rising clear and flipping out to its place
/// on a circle round the post, where they all go round together. Then they come back from the
/// biggest up, each [ringFlight] dropping down the post and squashing as it lands, and last the cap
/// drops on and wobbles.
///
/// Nodes: 'rings ring 0' to 'rings ring 4' and 'rings cap'.
///
/// The input:
/// - `play()`: the hop. It does nothing while one runs.
///
/// - `idle(on)`: 1 while the toy is at the front of the shelf, where it idles; 0 when it leaves.
///
/// With [calm] (reduced motion) only the cap hops and wobbles. The idle runs on [time] when given,
/// else on the clock.
MotionInputs ringsHopWith<N>(
  MotionScene<N> scene, {
  bool calm = false,
  Signal? time,
}) {
  final engine = scene.engine;
  final rings = [
    for (var i = 0; i < ringHeights.length; i++)
      engine.element(scene.node('rings ring $i'), const {
        'x': 0,
        'y': 0,
        'z': 0,
        'rotate': 0,
        'scaleY': 1,
      }),
  ];
  final cap = engine.element(scene.node('rings cap'), const {
    'y': 0,
    'rotate': 0,
  })..lane('wobble', mode: LaneMode.add, order: 1);
  var busyUntil = -1.0;
  // At the front it idles: the cap bobs and a ripple runs up the rings.
  final idle = calm
      ? (bool _) {}
      : idleOn(engine, [
          (cap, const OscillateParams(by: {'y': 0.015, 'rotate': 3}, ms: 2200)),
          for (final (i, ring) in rings.indexed)
            (
              ring,
              OscillateParams(
                by: const {'scaleY': 0.04},
                ms: 1800,
                phase: i / 5,
              ),
            ),
        ], time: time);

  void wobble(double at) => cap.run(
    kick,
    const KickParams(
      speed: {'rotate': 260},
      rest: {'rotate': 0},
      stiffness: 160,
      damping: 9,
    ),
    lane: 'wobble',
    at: at,
  );

  void hop() {
    final now = engine.time().current;
    if (now < busyUntil) return;
    if (calm) {
      busyUntil = now + 900;
      cap.run(
        keyframes,
        KeyframesParams(
          stops: [
            Keyframe(at: 220, to: const {'y': 0.12}, ease: Eases.quadOut),
            const Keyframe(at: 440, to: {'y': 0}, ease: Eases.quadIn),
          ],
        ),
      );
      wobble(now + 440);
      return;
    }
    busyUntil = now + ringsHopMs;
    final count = rings.length;
    for (final (i, ring) in rings.indexed) {
      ring.run(
        ringFlight,
        RingFlightParams(
          rest: ringHeights[i],
          // Five places round the circle; the top ring leaves first.
          slot: 360.0 * (count - 1 - i) / count,
          leaves: 300 + (count - 1 - i) * 200.0,
          returns: 2500 + i * 330.0,
          flip: i.isEven ? 1 : -1,
        ),
      );
    }
    final capBack = 2500 + (count - 1) * 330.0 + _in + _drop;
    cap.run(
      keyframes,
      KeyframesParams(
        stops: [
          Keyframe(at: 350, to: const {'y': 0.5}, ease: Eases.cubicOut),
          Keyframe(at: capBack, to: const {'y': 0.5}),
          Keyframe(at: capBack + 260, to: const {'y': 0}, ease: Eases.quadIn),
        ],
      ),
    );
    wobble(now + capBack + 260);
  }

  return {'play': hop, 'idle': (double on) => idle(on > 0.5)};
}
