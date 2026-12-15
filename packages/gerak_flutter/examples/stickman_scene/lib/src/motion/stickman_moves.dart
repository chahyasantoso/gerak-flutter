import 'dart:math' as math;

import 'package:gerak/gerak.dart';

import '../domain/scene_script.dart';

/// Radians of stride per ms: one full stride every [Script.strideMs].
const double _omega = 2 * math.pi / Script.strideMs;

/// Which leg or arm of a pair a walk move drives, as a share of the stride: 0 for the front one,
/// pi for the back one, half a stride behind.
typedef Stride = ({double phase});

/// The hip bobs up twice a stride, once on each footfall.
final walkHipBob = Move<void>(
  (t, _, _, _) => {'y': -math.sin(t * _omega).abs() * 7},
  name: 'walkHipBob',
);

/// The torso leans into the walk and rocks with each step.
final walkTorso = Move<void>(
  (t, _, _, _) => {'rotate': 10 + math.sin(t * _omega * 2) * 3},
  name: 'walkTorso',
);

/// A thigh swings back and forth.
final walkThigh = Move<Stride>(
  (t, _, s, _) => {'rotate': math.sin(t * _omega + s.phase) * 34},
  name: 'walkThigh',
);

/// A shin folds as its thigh swings forward and straightens as it plants.
final walkShin = Move<Stride>(
  (t, _, s, _) => {
    'rotate': math.max(0, math.sin(t * _omega + s.phase)) * 48 + 8,
  },
  name: 'walkShin',
);

/// An upper arm swings against its leg.
final walkArm = Move<Stride>(
  (t, _, s, _) => {'rotate': math.sin(t * _omega + s.phase + math.pi) * 28},
  name: 'walkArm',
);

/// A forearm bends further on the back swing.
final walkForearm = Move<Stride>(
  (t, _, s, _) => {
    'rotate': -18 - math.max(0, -math.sin(t * _omega + s.phase + math.pi)) * 26,
  },
  name: 'walkForearm',
);

/// The scarf flutters behind, twice a stride.
final walkScarf = Move<void>(
  (t, _, _, _) => {'rotate': -12 + math.sin(t * _omega * 2 - 0.6) * 14},
  name: 'walkScarf',
);

/// The waving forearm, added on top of where it rests.
final waveForearm = Move<void>(
  (t, _, _, _) => {'rotate': -35 + math.sin(t * 0.018) * 28},
  name: 'waveForearm',
);

/// The portal's gentle breathing, added on top of its scale.
final portalPulse = Move<void>(
  (t, _, _, _) => {'scale': 1 + math.sin(t * 0.006) * 0.08},
  name: 'portalPulse',
);
