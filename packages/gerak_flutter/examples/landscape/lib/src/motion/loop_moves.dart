import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

import '../domain/stage_size.dart';

// The looping moves. Each is pure in its own time, and every period divides `loopMs`, so the pose
// at 12 s is the pose at 0 and the scene loops with no seam.

double _wave(double t, double period, double phase) =>
    math.sin((t / period) * tau + phase);

/// A star's opacity swinging round its base.
final twinkle = Move<({double base, double amp, double period, double phase})>(
  (t, _, p, _) => {'opacity': p.base + p.amp * _wave(t, p.period, p.phase)},
  name: 'twinkle',
);

/// A cloud drifting right across [span] px, [cycles] times a loop, wrapping round, and bobbing.
/// It wraps from past the right edge to before the left one, so the wrap stays out of sight even
/// at the largest cloud's scale.
final cloudLoop =
    Move<
      ({
        double baseX,
        double span,
        double cycles,
        double ampY,
        double periodY,
        double phase,
      })
    >((t, _, p, _) {
      final u = ((t / loopMs) * p.cycles) % 1;
      return {
        'x': ((p.baseX + u * p.span + p.span) % p.span) - 320 - p.baseX,
        'y': p.ampY * _wave(t, p.periodY, p.phase),
      };
    }, name: 'cloudLoop');

/// A band of mist drifting side to side once a loop, and up and down twice.
final mistSway = Move<({double ampX, double ampY, double phase})>(
  (t, _, p, _) => {
    'x': p.ampX * _wave(t, loopMs, p.phase),
    'y': p.ampY * math.cos((t / 6000) * tau + p.phase),
  },
  name: 'mistSway',
);

/// A turn back and forth, for bamboo and lanterns.
final sway = Move<({double amp, double period, double phase})>(
  (t, _, p, _) => {'rotate': p.amp * _wave(t, p.period, p.phase)},
  name: 'sway',
);

/// A glint sliding side to side and flickering.
final shimmer =
    Move<({double ampX, double baseOpacity, double period, double phase})>(
      (t, _, p, _) => {
        'x': p.ampX * _wave(t, p.period, p.phase),
        'opacity': p.baseOpacity + 0.28 * _wave(t, p.period, p.phase + 1.1),
      },
      name: 'shimmer',
    );

/// The sun's slow bob and breath.
final sunPulse = Move<void>(
  (t, _, _, _) => {
    'y': 4 * _wave(t, 6000, 0),
    'scale': 1 + 0.015 * _wave(t, 4000, 0),
  },
  name: 'sunPulse',
);

/// The sun's glow on the lake, widening and brightening.
final glowPulse = Move<void>(
  (t, _, _, _) => {
    'scaleX': 1 + 0.06 * _wave(t, 3000, 0),
    'opacity': 0.8 + 0.12 * _wave(t, 2400, 0),
  },
  name: 'glowPulse',
);

/// A bird crossing once a loop, bobbing, its wings flapping as its height squashes.
final birdLoop =
    Move<
      ({
        double baseX,
        double span,
        double ampY,
        double flapPeriod,
        double phase,
      })
    >((t, _, p, _) {
      final u = (t / loopMs) % 1;
      return {
        'x': ((p.baseX + u * p.span) % p.span) - p.baseX - 180,
        'y': p.ampY * _wave(t, 6000, p.phase),
        'scaleY':
            0.45 +
            0.55 * math.sin((t / p.flapPeriod) * math.pi + p.phase).abs(),
      };
    }, name: 'birdLoop');

/// A petal drifting across and down, each a whole number of times a loop, swaying and spinning.
final petalLoop =
    Move<
      ({
        double baseX,
        double baseY,
        double spanX,
        double spanY,
        double cyclesX,
        double cyclesY,
        double ampX,
        double period,
        double spin,
        double phase,
      })
    >((t, _, p, _) {
      final ux = ((t / loopMs) * p.cyclesX) % 1;
      final uy = ((t / loopMs) * p.cyclesY) % 1;
      return {
        'x':
            ((p.baseX + ux * p.spanX) % p.spanX) -
            60 -
            p.baseX +
            p.ampX * _wave(t, p.period, p.phase),
        'y': ((p.baseY + uy * p.spanY) % p.spanY) - 40 - p.baseY,
        'rotate': (t / loopMs) * p.spin,
      };
    }, name: 'petalLoop');

/// The bicycle riding across [span] px once a loop, bouncing and rocking a little.
final bikeCruise = Move<({double span})>((t, _, p, _) {
  final u = (t / loopMs) % 1;
  return {
    'x': u * p.span,
    'y': 1.4 * _wave(t, 500, 0),
    'rotate': 0.8 * _wave(t, 1000, 0),
  };
}, name: 'bikeCruise');

/// The pelican bobbing on the saddle.
final pedal = Move<void>(
  (t, _, _, _) => {
    'y': 1.5 * _wave(t, 500, 0),
    'rotate': 1.8 * _wave(t, 1000, 0),
  },
  name: 'pedal',
);

/// [turns] whole turns a loop, for wheels and the crank.
final spinLoop = Move<({double turns})>(
  (t, _, p, _) => {'rotate': (t / loopMs) * p.turns * 360},
  name: 'spinLoop',
);

/// A water ring growing from where it began to [maxScale] and fading out over [ms]; the run ends
/// after, so as an exit it takes the ring out.
final waterRing = Move<({double maxScale, double ms})>((t, start, p, _) {
  if (t > p.ms) return null;
  final u = Eases.quadOut(t / p.ms);
  return {
    'scale': mix(start.pose['scale'] ?? 1, p.maxScale, u),
    'opacity': 0.85 * (1 - u),
  };
}, name: 'waterRing');

/// Adds [speed] to an `add` lane's speed and always springs it back to 0, however often it is
/// started again mid-swing. `kick` would settle on where the last kick had got to, so rapid taps
/// would ratchet the pelican up into the sky.
final impulse = Move<({Pose speed, double stiffness, double damping})>((
  t,
  start,
  p,
  _,
) {
  final options = SpringOptions(stiffness: p.stiffness, damping: p.damping);
  final end = springMemory(options, 1e-4) * 1000;
  if (t >= end + 1) return null;
  if (t >= end) return {for (final key in p.speed.keys) key: 0.0};
  return {
    for (final MapEntry(:key, value: added) in p.speed.entries)
      key: spring(
        start.pose[key] ?? 0,
        (start.speed[key] ?? 0) + added,
        t / 1000,
        options,
      ).offset,
  };
}, name: 'impulse');
