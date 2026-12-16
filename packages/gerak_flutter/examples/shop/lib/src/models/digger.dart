import 'dart:math' as math;

import 'package:gerak/rig.dart' show Joint;

import 'toy_glb.dart';

/// The digger's arm as a gerak rig chain: each joint's bone length and its rest turn relative to
/// its parent, in degrees, which is also its node's rest rotation about z.
const diggerJoints = [
  Joint(name: 'boom', length: 0.5, rest: 45),
  Joint(name: 'stick', parent: 'boom', length: 0.5, rest: -135),
  Joint(name: 'bucket', parent: 'stick', length: 0.24, rest: -15),
];

/// How far apart the exploded view pulls each joint from its parent, along the parent's bone.
const _jointGap = 0.09;

/// The Dig-It Digger, made by tool/blender/digger.py: a chunky toy excavator standing side-on, its
/// cab on the near side and its arm reaching towards +x.
///
/// Parts:
/// - 'tracks', the undercarriage. Its origin is on the floor under the turntable, 0.12 behind the
///   toy's centre, so the whole digger, arm and all, is centred.
/// - 'body', the house, a child of 'tracks'. Its origin is on the slew axis, on top of the
///   turntable.
/// - 'arm', the shoulder: a plain node in the house at the boom's foot.
/// - 'boom', 'stick' and 'bucket', the arm's joints from [diggerJoints], each a child of the one
///   before. Each one's origin is its joint, its bone runs along its +x, and each after the boom
///   sits at the end of its parent's bone. At rest each is turned by its joint's rest about z.
const diggerSpec = ToySpec(
  parts: ['tracks', 'body', 'arm', 'boom', 'stick', 'bucket'],
  exploded: {
    'tracks': {'y': -0.03},
    'body': {'y': 0.3},
    // Out along the boom's bone, which rests at 45 degrees.
    'boom': {'x': _jointGap * math.sqrt1_2, 'y': _jointGap * math.sqrt1_2},
    'stick': {'x': _jointGap},
    'bucket': {'x': _jointGap},
  },
);
