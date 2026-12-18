import 'dart:math' as math;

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

/// How often the shooting stars come round: three, at [_streaks]' times in each round.
const shootingEveryMs = 36000.0;

/// How long a shooting star streaks for, in ms.
const _streakMs = 750.0;

/// The shooting stars in each round: when each starts, in ms, and where it goes from and to.
const _streaks = [
  (at: 6000.0, from: (x: 300.0, y: 120.0), to: (x: 140.0, y: 205.0)),
  (at: 17500.0, from: (x: 70.0, y: 95.0), to: (x: 250.0, y: 175.0)),
  (at: 29000.0, from: (x: 335.0, y: 250.0), to: (x: 195.0, y: 320.0)),
];

/// The sky, for `dart run gerak_flutter:check`: see [skyWith].
MotionInputs sky<N>(MotionScene<N> scene) => skyWith(scene);

/// The night sky over the shelf, in [skyWidth] by [skyHeight] px: snow falls without end, each
/// flake (`flake 0` and on) at its own pace, the nearer and bigger ones faster, drifting from side
/// to side; every [sleighEveryMs] the sleigh (`sleigh`) flies across along [sleighPath],
/// turning with it; and now and then a shooting star (`shooting star`) streaks across the top of
/// the sky, its `tail` (0 to 1) growing behind it as it goes and its `rotate` its heading. No
/// inputs.
///
/// With [calm] (reduced motion) the flakes hang still where they are, and the sleigh and the
/// shooting stars stay away. When [time] is given, every sky loop runs on it so the sky can pause
/// while covered.
MotionInputs skyWith<N>(
  MotionScene<N> scene, {
  bool calm = false,
  double seed = 1225,
  Signal? time,
}) {
  final engine = scene.engine;
  final random = seeded(seed);
  final clock = time ?? engine.time();
  final now = clock.current;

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
      EaseToParams(
        to: const {'y': skyHeight + 12},
        ms: fall,
        ease: Eases.linear,
      ),
      at: now - height / skyHeight * fall,
      time: clock,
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
        time: clock,
      );
  }

  final sleigh = engine.element(scene.node('sleigh'), const {
    'x': -100,
    'y': 250,
    'rotate': 0,
  });
  if (!calm) {
    // One round of the loop is the flight, then the wait off the right edge till the next: the
    // loop holds where the flight ended.
    sleigh.run(
      loop(along, ms: sleighEveryMs),
      AlongParams(path: sleighPath, ms: sleighFlightMs, rotate: true),
      at: now + 3500,
      time: clock,
    );
  }
  final star = engine.element(scene.node('shooting star'), {
    'x': _streaks.last.to.x,
    'y': _streaks.last.to.y,
    'rotate': 0,
    'tail': 0,
    'opacity': 0,
  });
  if (!calm) {
    // Between streaks it moves on to the next one's start unseen, so it never jumps.
    final stops = <Keyframe>[];
    for (final streak in _streaks) {
      final heading =
          math.atan2(streak.to.y - streak.from.y, streak.to.x - streak.from.x) *
          180 /
          math.pi;
      stops.addAll([
        Keyframe(
          at: streak.at - 1000,
          to: {
            'x': streak.from.x,
            'y': streak.from.y,
            'rotate': heading,
            'tail': 0,
            'opacity': 0,
          },
        ),
        Keyframe(at: streak.at, to: const {'opacity': 0}),
        Keyframe(at: streak.at + 120, to: const {'opacity': 1}),
        Keyframe(
          at: streak.at + _streakMs * 0.45,
          to: const {'tail': 1},
          ease: Eases.sineOut,
        ),
        Keyframe(
          at: streak.at + _streakMs,
          to: {'x': streak.to.x, 'y': streak.to.y, 'opacity': 0, 'tail': 0.5},
          ease: Eases.sineIn,
        ),
      ]);
    }
    // After the last streak the loop holds it, hidden, till the next round.
    star.run(
      loop(keyframes, ms: shootingEveryMs),
      KeyframesParams(stops: stops),
      time: clock,
    );
  }
  return const {};
}
