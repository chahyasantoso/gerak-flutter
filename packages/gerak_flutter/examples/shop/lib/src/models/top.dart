import 'toy_glb.dart';

/// The Whirl Top, made by tool/blender/top.py. The model's origin is the point of its steel tip,
/// where it touches the floor, so turning 'body' spins and tilts the top on its tip. 'tip' and
/// 'stem' (the twist handle, its origin where it leaves the crown) are under 'body'.
const topSpec = ToySpec(
  parts: ['body', 'tip', 'stem'],
  exploded: {
    'body': {'y': 0.14},
    'tip': {'y': -0.12},
    'stem': {'y': 0.24},
  },
);
