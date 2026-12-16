import 'dart:math' as math;

import 'toy_glb.dart';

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
/// - 'boom', 'stick' and 'bucket', the arm's joints from `diggerJoints` (in
///   lib/src/motion/digger_dig.dart), each a child of the one before. Each one's origin is its joint, its bone runs along its +x, and each after the boom
///   sits at the end of its parent's bone. At rest each is turned by its joint's rest about z.
/// - 'snow', a heap of snow on the floor at the front right, where the digger digs. Its origin is in
///   the middle of its base.
const diggerSpec = ToySpec(
  parts: ['tracks', 'body', 'arm', 'boom', 'stick', 'bucket', 'snow'],
  exploded: {
    'tracks': {'y': -0.03},
    'body': {'y': 0.3},
    // Out along the boom's bone, which rests at 45 degrees.
    'boom': {'x': _jointGap * math.sqrt1_2, 'y': _jointGap * math.sqrt1_2},
    'stick': {'x': _jointGap},
    'bucket': {'x': _jointGap},
  },
);
