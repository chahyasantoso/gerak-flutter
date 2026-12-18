import 'dart:math' as math;

import 'package:gerak/gerak.dart' show Signal;
import 'package:gerak/moves.dart';
import 'package:gerak/rig.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

import 'idle.dart';

import 'specks.dart';

/// The digger's arm as a gerak rig chain: each joint's bone length and its rest turn relative to
/// its parent, in degrees, which is also its node's rest rotation about z. tool/blender/digger.py
/// builds the arm to match.
const diggerJoints = [
  Joint(name: 'boom', length: 0.5, rest: 45),
  Joint(name: 'stick', parent: 'boom', length: 0.5, rest: -135),
  Joint(name: 'bucket', parent: 'stick', length: 0.24, rest: -15),
];

/// Where the arm's pivot is from the slew axis, in the house: out along the arm, and to its side.
const _shoulderOut = 0.27, _shoulderSide = 0.09;

/// How high the arm's pivot is above the floor.
const diggerShoulderHeight = 0.48;

/// Where the snow heap is from the slew axis: its direction in degrees and its distance.
final _heap = (
  angle: math.atan2(-0.44, 0.54) * 180 / math.pi,
  distance: math.sqrt(0.54 * 0.54 + 0.44 * 0.44),
);

/// How far the bucket's pin is from the snow it digs, as it starts to dig.
const _pinOverSnow = 0.15;

/// The heap's top, above the floor.
const _heapTop = 0.17;

/// How long a dig takes, in ms.
const digMs = 3700.0;

/// The digger's dig, for `dart run gerak_flutter:check`: see [diggerDigWith].
MotionInputs diggerDig<N>(MotionScene<N> scene) => diggerDigWith(scene);

/// The Dig-It Digger digs snow. Its arm is a gerak rig: `boom` and `stick` reach the bucket's pin
/// for a target by two-bone IK, and the bucket turns on the stick by FK. A derive turns the rig's
/// angles into each joint node's `rotate`; the house slews on `rotateY`.
///
/// Nodes: 'digger body', 'digger boom', 'digger stick', 'digger bucket', 'digger snow' (the heap),
/// and specks of snow from 'digger bucket'. The rig's own nodes (`'digger rig <name>'`: its driver,
/// the point it reaches for and its joints) are not drawn.
///
/// Inputs:
/// - `play()`: slews to the heap, scoops from it, swings and dumps the snow, and comes back.
/// - `dig(angle, distance)`: the same, at a spot on the floor, given from the slew axis as a
///   direction in degrees (0 along the arm at rest, -90 towards the toy's front) and a distance.
///
/// Both do nothing while a dig runs. With [calm] (reduced motion) the bucket only nods. The idle
/// runs on [time] when given, else on the clock.
MotionInputs diggerDigWith<N>(
  MotionScene<N> scene, {
  bool calm = false,
  Signal? time,
}) {
  final engine = scene.engine;
  final restPin = _pinAtRest();
  final body = engine.element(scene.node('digger body'), const {'rotateY': 0});
  final driver = engine.element(scene.node('digger rig driver'), const {
    'x': 0,
    'y': 0,
    'rotate': 0,
    'bucket': 0,
  });
  final reach = engine.element(scene.node('digger rig reach'), {
    'x': restPin.x,
    'y': restPin.y,
  });
  final heap = engine.element(scene.node('digger snow'), const {
    'scaleY': 1,
    'scaleX': 1,
  });
  final chain = rig(
    engine,
    driver,
    RigSpec(
      joints: diggerJoints,
      ik: TwoBoneIk(
        upper: 'boom',
        lower: 'stick',
        target: IkFollow(reach),
        // The elbow, where the boom meets the stick, stays up.
        bend: Bend.ccw,
      ),
    ),
    (joint) => scene.node('digger rig $joint'),
  );
  // Each joint node turns by its own angle less its parent's, from its rest.
  for (final joint in diggerJoints) {
    final own = chain[joint.name]!;
    final parent = joint.parent == null ? null : chain[joint.parent]!;
    engine.derive(
      scene.node('digger ${joint.name}'),
      [own, ?parent],
      (poses) => {
        'rotate':
            (poses[0]['rotate'] ?? 0) -
            (poses.length > 1 ? poses[1]['rotate'] ?? 0 : 0) -
            joint.rest,
      },
    );
  }

  var busyUntil = -1.0;
  final random = seeded(7);
  // At the front it idles: the bucket nods and the house turns a little, back and forth.
  final idle = calm
      ? (bool _) {}
      : idleOn(engine, [
          (driver, const OscillateParams(by: {'bucket': 7}, ms: 2600)),
          (body, const OscillateParams(by: {'rotateY': 5}, ms: 5200)),
        ], time: time);

  void scoop(double angle, double distance, {required bool fromHeap}) {
    final now = engine.time().current;
    if (now < busyUntil) return;
    busyUntil = now + (calm ? 900 : digMs);
    if (calm) {
      driver.run(
        keyframes,
        const KeyframesParams(
          stops: [
            Keyframe(at: 400, to: {'bucket': 25}),
            Keyframe(at: 900, to: {'bucket': 0}),
          ],
          smooth: SmoothEnd.rest,
        ),
      );
      return;
    }
    // Slew so the arm, beside the axis, points at the spot; then reach out along it.
    final along = math.sqrt(
      math.max(distance * distance - _shoulderSide * _shoulderSide, 0),
    );
    final slew = angle - math.atan2(_shoulderSide, along) * 180 / math.pi;
    final out = (along - _shoulderOut).clamp(0.18, 0.78);
    final surface = (fromHeap ? _heapTop : 0.0) - diggerShoulderHeight;
    final pin = surface + _pinOverSnow;
    final dump = slew < 0 ? slew + 50 : slew - 50;

    body.run(
      keyframes,
      KeyframesParams(
        stops: [
          Keyframe(at: 600, to: {'rotateY': slew}),
          Keyframe(at: 2000, to: {'rotateY': slew}),
          Keyframe(at: 2500, to: {'rotateY': dump}),
          Keyframe(at: 2900, to: {'rotateY': dump}),
          const Keyframe(at: digMs, to: {'rotateY': 0}),
        ],
        smooth: SmoothEnd.rest,
      ),
    );
    reach.run(
      keyframes,
      KeyframesParams(
        stops: [
          const Keyframe(at: 600, to: {'x': 0.34, 'y': 0.04}),
          Keyframe(at: 1000, to: {'x': out + 0.05, 'y': pin + 0.12}),
          Keyframe(at: 1350, to: {'x': out, 'y': pin - 0.02}),
          Keyframe(at: 1850, to: {'x': out - 0.13, 'y': pin + 0.02}),
          const Keyframe(at: 2400, to: {'x': 0.34, 'y': 0.1}),
          const Keyframe(at: 2900, to: {'x': 0.42, 'y': 0.02}),
          Keyframe(at: digMs, to: {'x': restPin.x, 'y': restPin.y}),
        ],
        smooth: SmoothEnd.rest,
      ),
    );
    driver.run(
      keyframes,
      const KeyframesParams(
        stops: [
          Keyframe(at: 600, to: {'bucket': 40}),
          Keyframe(at: 1000, to: {'bucket': 50}),
          Keyframe(at: 1350, to: {'bucket': 35}),
          Keyframe(at: 1850, to: {'bucket': -80}),
          Keyframe(at: 2400, to: {'bucket': -80}),
          Keyframe(at: 2700, to: {'bucket': 60}),
          Keyframe(at: 2900, to: {'bucket': 60}),
          Keyframe(at: digMs, to: {'bucket': 0}),
        ],
        smooth: SmoothEnd.rest,
      ),
    );
    if (fromHeap) {
      heap.run(
        keyframes,
        const KeyframesParams(
          stops: [
            Keyframe(at: 1500, to: {'scaleY': 1, 'scaleX': 1}),
            Keyframe(at: 1850, to: {'scaleY': 0.8, 'scaleX': 1.06}),
            Keyframe(at: 3100, to: {'scaleY': 0.8, 'scaleX': 1.06}),
            Keyframe(at: 3700, to: {'scaleY': 1, 'scaleX': 1}),
          ],
          smooth: SmoothEnd.rest,
        ),
      );
    }
    // Snow flicks up as the bucket curls, and falls from it as it dumps.
    final flick = now + 1800, fall = now + 2750;
    for (var i = 0; i < 4; i++) {
      throwSpeck(
        scene,
        'digger bucket',
        SpeckKind.snow,
        DriftParams(
          vx: (random() - 0.5) * 0.5,
          vy: 0.7 + random() * 0.4,
          vz: (random() - 0.5) * 0.5,
          gravity: 3,
          ms: 650,
        ),
        dx: 0.2,
        at: flick,
      );
    }
    for (var i = 0; i < 6; i++) {
      throwSpeck(
        scene,
        'digger bucket',
        SpeckKind.snow,
        DriftParams(
          vx: (random() - 0.5) * 0.3,
          vy: -0.1 - random() * 0.2,
          vz: (random() - 0.5) * 0.3,
          gravity: 3.2,
          ms: 520,
          fadeFrom: 0.75,
        ),
        dx: 0.12 + random() * 0.1,
        at: fall,
      );
    }
  }

  return {
    'idle': (double on) => idle(on > 0.5),
    'play': () => scoop(_heap.angle, _heap.distance, fromHeap: true),
    'dig': (double angle, double distance) =>
        scoop(angle, distance, fromHeap: false),
  };
}

/// Where the stick's end, the bucket's pin, is at rest, from the arm's pivot: x along the arm, y up.
({double x, double y}) _pinAtRest() {
  var x = 0.0, y = 0.0, turn = 0.0;
  for (final joint in diggerJoints.take(2)) {
    turn += joint.rest;
    x += joint.length * math.cos(turn * math.pi / 180);
    y += joint.length * math.sin(turn * math.pi / 180);
  }
  return (x: x, y: y);
}
