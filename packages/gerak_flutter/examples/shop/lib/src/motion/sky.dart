import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

/// The night sky's own space, in px: the stage fits it in, cropping its sides or top and bottom.
const skyWidth = 400.0;
const skyHeight = 900.0;

/// How many snowflakes fall: `flake 0` and on.
const flakeCount = 48;

/// How often the sleigh crosses the sky, and how long one crossing takes, in ms.
const sleighEveryMs = 20000.0;
const sleighFlightMs = 7500.0;

/// The sleigh's way across the sky, from just off its left edge, rising and dipping, to just off
/// its right edge.
final MotionPath sleighPath = pathOf(const [
  Cubic(0, 0, 190, -80, 380, 60, 600, -110),
]);

/// The sky, for `dart run gerak_flutter:check`: see [skyWith].
MotionInputs sky<N>(MotionScene<N> scene) => skyWith(scene);

/// The night sky over the shelf, in [skyWidth] by [skyHeight] px: snow falls without end, each
/// flake (`flake 0` and on) at its own pace, the nearer and bigger ones faster, drifting from side
/// to side; and every [sleighEveryMs] the sleigh (`sleigh`) flies across along [sleighPath],
/// turning with it. No inputs.
///
/// With [calm] (reduced motion) the flakes hang still where they are and the sleigh stays away.
MotionInputs skyWith<N>(
  MotionScene<N> scene, {
  bool calm = false,
  double seed = 1225,
}) {
  final engine = scene.engine;
  final random = seeded(seed);
  final now = engine.time().current;

  for (var i = 0; i < flakeCount; i++) {
    final x = random() * skyWidth;
    final near = random();
    final fall = 7000 + (1 - near) * 9000;
    final height = random() * skyHeight;
    final flake = engine.element(scene.node('flake $i'), {
      'x': x,
      'y': calm ? height : -12,
      'scale': 0.45 + near * 0.9,
    });
    if (calm) continue;
    // Already part of the way down at the start, so the sky is full of snow from the first frame.
    flake.run(
      loop(easeTo, ms: fall),
      EaseToParams(to: const {'y': skyHeight + 12}, ms: fall, ease: Eases.linear),
      at: now - height / skyHeight * fall,
    );
    flake
      ..lane('drift', mode: LaneMode.add, order: 1)
      ..run(
        oscillate,
        OscillateParams(
          by: {'x': 6 + near * 12},
          ms: 2800 + random() * 3200,
          phase: random(),
        ),
        lane: 'drift',
      );
  }

  final sleigh = engine.element(scene.node('sleigh'), const {
    'x': -100,
    'y': 250,
    'rotate': 0,
  });
  if (!calm) {
    // One run of the loop is the flight and then the wait off the right edge till the next.
    const flight = sleighFlightMs / sleighEveryMs;
    sleigh.run(
      loop(along, ms: sleighEveryMs),
      AlongParams(
        path: sleighPath,
        ms: sleighEveryMs,
        rotate: true,
        ease: (u) => u < flight ? u / flight : 1.0,
      ),
      at: now + 3500,
    );
  }
  return const {};
}
