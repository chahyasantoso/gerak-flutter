import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

/// How long the old look takes to melt off the screen, in ms.
const meltMs = 1700.0;

/// How long the old look takes to fade out with reduced motion, in ms.
const meltCalmMs = 320.0;

/// How fast the melting edge ripples, in degrees per ms.
const _waveSpeed = 0.2;

/// A drip that runs down ahead of the melting edge: [x] across the screen as a share of its width,
/// [width] in px, [start] in ms after the melt starts, [reach] how far below where the edge was
/// then it runs, as a share of the screen's height, and [runMs] how long it takes to get there.
typedef MeltDrip = ({
  double x,
  double width,
  double start,
  double reach,
  double runMs,
});

/// How many drips run down ahead of the edge.
const meltDripCount = 7;

/// The drips, spread across the screen.
final List<MeltDrip> meltDrips = () {
  final random = seeded(1225);
  return [
    for (var i = 0; i < meltDripCount; i++)
      (
        x: (i + 0.5) / meltDripCount + (random() - 0.5) * 0.06,
        width: 4 + random() * 4,
        start: meltMs * (0.05 + random() * 0.5),
        reach: 0.14 + random() * 0.16,
        runMs: 450 + random() * 300,
      ),
  ];
}();

/// Where the melting edge is [t] ms into the melt, as a share of the screen's height from the top:
/// just above the screen at first, gathering speed as it goes, and past the bottom at the end.
double meltFrontAt(double t) {
  final u = (t / meltMs).clamp(0.0, 1.0);
  return -0.06 + 1.36 * (0.45 * u + 0.55 * u * u);
}

/// Where the tip of [drip] is [t] ms into the melt, as a share of the screen's height: on the edge
/// until it starts, then running down fast and slowing, until the edge catches it up.
double _dripAt(MeltDrip drip, double t) {
  final front = meltFrontAt(t);
  if (t <= drip.start) return front;
  final u = math.min(1.0, (t - drip.start) / drip.runMs);
  final run = 1 - math.pow(1 - u, 3).toDouble();
  return math.max(front, meltFrontAt(drip.start) + drip.reach * run);
}

/// A melting sheet's pose at rest: the old look covers the whole screen. Its keys:
/// - `front`: where the melting edge is, as a share of the screen's height (below 0: not yet in);
/// - `wave`: how far the edge's ripple has run, in degrees;
/// - `d0`, `d1`, ...: where each of [meltDrips]' tips is, as a share of the screen's height;
/// - `opacity`.
final Pose meltRest = {
  'front': meltFrontAt(0),
  'wave': 0,
  'opacity': 1,
  for (var i = 0; i < meltDripCount; i++) 'd$i': meltFrontAt(0),
};

/// Parameters for [melt]: nothing to set, as the whole melt is one shape.
final class MeltParams {
  const MeltParams();
}

/// The old look melts off the screen: its edge comes down from the top, rippling, faster and
/// faster, and the drips run down ahead of it until it catches them up.
final melt = Move<MeltParams>((t, start, _, _) {
  if (t >= meltMs) return null;
  return {
    'front': meltFrontAt(t),
    'wave': t * _waveSpeed,
    'opacity': 1,
    for (var i = 0; i < meltDripCount; i++) 'd$i': _dripAt(meltDrips[i], t),
  };
}, name: 'melt');

/// The look's melt, for `dart run gerak_flutter:check`: see [meltWith].
MotionInputs melting<N>(MotionScene<N> scene) => meltWith(scene);

/// The shop changes between its night and its snowy day by melting the old look off the screen.
/// The app takes a picture of the screen as it was and changes the look under it at once; the
/// picture is a 'melt sheet' node that this motion melts away, and the node goes when it is gone.
///
/// The input:
/// - `melt()`: a new sheet melts. One that is still melting goes at once, its melt cut short, as
///   the new picture already shows it.
///
/// With [calm] (reduced motion) the sheet only fades out, quickly.
MotionInputs meltWith<N>(MotionScene<N> scene, {bool calm = false}) {
  final engine = scene.engine;
  Element<N>? melting;
  return {
    'melt': () {
      melting?.remove(now: true);
      final sheet = melting = engine.element(
        scene.node('melt sheet'),
        meltRest,
      );
      if (calm) {
        sheet.removeWith(
          easeTo,
          EaseToParams(
            to: const {'opacity': 0},
            ms: meltCalmMs,
            ease: Eases.sineInOut,
          ),
        );
      } else {
        sheet.removeWith(melt, const MeltParams());
      }
    },
  };
}
