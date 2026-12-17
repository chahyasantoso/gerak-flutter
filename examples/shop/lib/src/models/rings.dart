import 'toy_glb.dart';

/// The Stacking Rings, made by tool/blender/rings.py: five plush rings on a weighted base.
///
/// Every part is a child of the model's root. 'peg' is the base with its beech post, its origin in
/// the middle of the base on the floor. 'ring 0' (the biggest, red, at the bottom) to 'ring 4' (the
/// smallest, blue, at the top) each have their origin at their own centre, on the post's axis, so a
/// ring lifts straight up off the post and turns about its middle. 'cap' is the ball on top of the
/// post, its origin at its centre. The base and the cap take the paint; the rings keep their own
/// colours.
const ringsSpec = ToySpec(
  parts: ['peg', 'ring 0', 'ring 1', 'ring 2', 'ring 3', 'ring 4', 'cap'],
  exploded: {
    'ring 0': {'y': 0.06},
    'ring 1': {'y': 0.12},
    'ring 2': {'y': 0.18},
    'ring 3': {'y': 0.24},
    'ring 4': {'y': 0.3},
    'cap': {'y': 0.4},
  },
);
