import 'toy_glb.dart';

/// The Wind-up Robot, made by tool/blender/robot.py: a tin robot in a Santa hat.
///
/// 'body' (the torso, its origin at the hips) is a child of the model's root and carries 'head'
/// (its origin at the neck; the Santa hat is part of it), 'armL' and 'armR' (their origins at the
/// shoulders, the arms hanging down) and 'key' (its origin where its axle meets the back; the axle
/// points backwards, so 'rotate' turns the key about it). 'legL' and 'legR' (their origins at the
/// hips) are children of the root, so their feet stay on the floor when the body sways. 'L' is
/// the arm or leg at -x, on the left of the picture. The body and the head take the paint.
const robotSpec = ToySpec(
  parts: ['body', 'head', 'armL', 'armR', 'legL', 'legR', 'key'],
  // The body lifts off the legs rather than the legs sinking through the floor; the head, arms
  // and key ride on it and move out from it. In an imported model 'z' points to the toy's front,
  // so the key's negative 'z' pulls it out backwards.
  exploded: {
    'body': {'y': 0.12},
    'head': {'y': 0.2},
    'armL': {'x': -0.16},
    'armR': {'x': 0.16},
    'legL': {'x': -0.07},
    'legR': {'x': 0.07},
    'key': {'z': -0.22},
  },
);
