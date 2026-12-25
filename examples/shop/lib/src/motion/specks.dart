import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart' show MotionScene;

/// What a speck is: a lump of snow, a puff of smoke or a snowflake.
enum SpeckKind { snow, smoke, flake }

/// A speck's pose at rest, unseen. Specks are small things the toys and the tree throw into the 3D
/// scene, each a flat picture that faces the camera: a lump of snow, a puff of smoke, a snowflake.
/// Whatever stands in front of one hides it. A motion makes each one ahead of time and starts its
/// [drift] when it is thrown. The app finds where it starts, the node its props name, in the first
/// frame it shows; its pose moves it from there:
/// - `x`, `y` and `z`: how far it has gone from that start, in scene units (y up);
/// - `scale`: its size, times its kind's own;
/// - `opacity`.
///
/// A motion asks for one as `scene.node('speck', props)`, with props:
/// - `from`: the node it starts at, as `'<toy> <part>'` or `'tree'`;
/// - `dx`, `dy`, `dz`: where on that node, in the node's own units, default 0;
/// - `kind`: a [SpeckKind]'s index.
const Pose speckRest = {'x': 0, 'y': 0, 'z': 0, 'scale': 1, 'opacity': 0};

/// Parameters for [drift].
final class DriftParams {
  /// The speck's speed as it starts, in scene units per second.
  final double vx, vy, vz;

  /// How fast it falls faster, in scene units per second per second; negative rises.
  final double gravity;

  /// How much bigger it grows by the end: 1 doubles it.
  final double grow;

  /// How long it lasts, in ms.
  final double ms;

  /// Where in its life it starts to fade, from 0 to 1.
  final double fadeFrom;

  const DriftParams({
    this.vx = 0,
    this.vy = 0,
    this.vz = 0,
    this.gravity = 0,
    this.grow = 0,
    required this.ms,
    this.fadeFrom = 0.6,
  });
}

/// A speck flies from where it starts, falls or rises, grows and fades out over [DriftParams.ms].
final drift = Move<DriftParams>((t, start, p, _) {
  if (t >= p.ms) return null;
  final s = t / 1000;
  final u = t / p.ms;
  return {
    'x': p.vx * s,
    'y': p.vy * s - p.gravity * s * s / 2,
    'z': p.vz * s,
    'scale': 1 + p.grow * u,
    // It shows over its first 80 ms, so it never pops in.
    'opacity':
        math.min(1, t / 80) *
        (u <= p.fadeFrom ? 1 : (1 - u) / (1 - p.fadeFrom)),
  };
}, name: 'drift');

/// Makes a speck of [kind] that is thrown from [from] (and [dx], [dy], [dz] on it) at [at], default
/// now, with [params], and goes when its drift ends.
void throwSpeck<N>(
  MotionScene<N> scene,
  String from,
  SpeckKind kind,
  DriftParams params, {
  double dx = 0,
  double dy = 0,
  double dz = 0,
  double? at,
}) {
  scene.engine
      .element(
        scene.node('speck', {
          'from': from,
          'dx': dx,
          'dy': dy,
          'dz': dz,
          'kind': kind.index.toDouble(),
        }),
        speckRest,
      )
      .removeWith(drift, params, at: at);
}
