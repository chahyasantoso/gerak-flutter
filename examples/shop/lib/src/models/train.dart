import 'toy_glb.dart';

/// The Figure-Eight Train, made by tool/blender/train.py: a wooden engine and tender that loop a
/// figure-eight track on a wooden board.
///
/// Parts:
/// - 'base', the board. Its origin is on the floor at the toy's centre.
/// - 'track', the rails, laid along `trainTrackCubics` (lib/src/motion/train_track.dart). Its origin
///   is at rail height and its x-y plane is the path's: x to the toy's right, y towards its front.
///   Its +z points down, so the exploded view lifts what is in it with a negative z.
/// - 'engine', the engine and tender as one, in 'track' at the path's start and turned to face
///   along it. Its +x is forward, its origin at rail height midway along the train.
/// - 'chimney', on the engine, its origin where it meets the boiler.
/// - 'chimney mouth', a plain node in 'chimney' at the chimney's top, where the shop puffs steam
///   from.
const trainSpec = ToySpec(
  parts: ['base', 'track', 'engine', 'chimney', 'chimney mouth'],
  exploded: {
    'track': {'y': 0.08},
    'engine': {'z': -0.16},
    'chimney': {'z': -0.08},
  },
);
