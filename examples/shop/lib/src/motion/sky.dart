import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;

/// The night sky's own space, in px: the stage fits it in, cropping its sides or top and bottom.
const skyWidth = 400.0;
const skyHeight = 900.0;

/// How many snowflakes fall.
const flakeCount = 48;

/// One snowflake's way down the sky, in the sky's px and ms: it falls the sky's height in
/// [fallMs], from just above its top to just below its bottom, then starts again at the top,
/// drifting from side to side as it goes.
final class FlakeWay {
  /// Where across the sky it falls, before its drift.
  final double x;

  /// How big it is: the nearer flakes are bigger, and fall faster.
  final double scale;

  /// How long it takes to fall the sky's height.
  final double fallMs;

  /// How far down the sky it is as the snow starts, from 0 to 1.
  final double from;

  /// How far it drifts to either side, how long one drift there and back takes, and where in
  /// the drift it starts, from 0 to 1.
  final double driftBy, driftMs, driftPhase;

  const FlakeWay({
    required this.x,
    required this.scale,
    required this.fallMs,
    required this.from,
    required this.driftBy,
    required this.driftMs,
    required this.driftPhase,
  });

  /// Where it is across the sky [t] ms after the snow started.
  double xAt(double t) =>
      x + driftBy * math.sin(2 * math.pi * (t / driftMs + driftPhase));

  /// Where it is down the sky [t] ms after the snow started.
  double yAt(double t) {
    final u = (t / fallMs + from) % 1;
    return -12 + (skyHeight + 24) * u;
  }
}

/// The [flakeCount] snowflakes the sky drawn from [seed]: each where it falls, how big and how
/// fast, and how it drifts.
List<FlakeWay> snowfall({double seed = 1225}) {
  final random = seeded(seed);
  final flakes = <FlakeWay>[];
  for (var i = 0; i < flakeCount; i++) {
    final x = random() * skyWidth;
    final near = random();
    final height = random() * skyHeight;
    final driftMs = 2800 + random() * 3200;
    flakes.add(
      FlakeWay(
        x: x,
        scale: 0.45 + near * 0.9,
        fallMs: 7000 + (1 - near) * 9000,
        // Already part of the way down, so the sky is full of snow from the first frame.
        from: height / skyHeight,
        driftBy: 6 + near * 12,
        driftMs: driftMs,
        driftPhase: random(),
      ),
    );
  }
  return flakes;
}

/// The snow's one move: its pose's `t` is how long it has fallen, in ms, and never ends.
final _snowing = Move<Object?>((t, _, _, _) => {'t': t}, name: 'snowing');

/// How often the sleigh crosses the sky, and how long one crossing takes, in ms.
const sleighEveryMs = 20000.0;
const sleighFlightMs = 7500.0;

/// The sleigh's way across the sky, from just off its left edge, rising and dipping, to just off
/// its right edge.
final MotionPath sleighPath = pathOf(const [
  Cubic(0, 0, 190, -80, 380, 60, 600, -110),
]);

/// How often each of the shooting stars comes round.
const shootingEveryMs = 36000.0;

/// How long a shooting star streaks for, in ms.
const _streakMs = 750.0;

/// The shooting stars: when each starts in a round, in ms, and where it goes from and to.
const _streaks = [
  (at: 6000.0, from: (x: 300.0, y: 120.0), to: (x: 140.0, y: 205.0)),
  (at: 17500.0, from: (x: 70.0, y: 95.0), to: (x: 250.0, y: 175.0)),
  (at: 29000.0, from: (x: 335.0, y: 250.0), to: (x: 195.0, y: 320.0)),
];

/// The sky, for `dart run gerak_flutter:check`: see [skyWith].
MotionInputs sky<N>(MotionScene<N> scene) => skyWith(scene);

/// The night sky over the shelf, in [skyWidth] by [skyHeight] px: snow (`snow`) falls without
/// end, each flake at its own pace, the nearer and bigger ones faster, drifting from side to side;
/// every [sleighEveryMs] the sleigh (`sleigh`) flies across along [sleighPath],
/// turning with it; and now and then a shooting star (`shooting star 1` to `3`) streaks across the top of
/// the sky, its `tail` (0 to 1) growing behind it as it goes and its `rotate` its heading. No
/// inputs.
///
/// The snow is one node, whose props' `flakes` are its [FlakeWay]s and whose pose's `t` is how
/// long it has fallen, in ms: the app draws every flake where its way has it then. One node and
/// one move for the whole snow, where a node for each flake had the engine pose and write
/// [flakeCount] of them every frame.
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
  final now = (time ?? engine.time()).current;

  final snow = engine.element(
    scene.node('snow', {'flakes': snowfall(seed: seed)}),
    const {'t': 0},
  );
  if (!calm) snow.run(_snowing, null, time: time);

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
      time: time,
    );
  }
  for (final (i, streak) in _streaks.indexed) {
    final (:at, :from, :to) = streak;
    final star = engine.element(scene.node('shooting star ${i + 1}'), {
      'x': from.x,
      'y': from.y,
      'rotate': math.atan2(to.y - from.y, to.x - from.x) * 180 / math.pi,
      'tail': 0,
      'opacity': 0,
    });
    if (calm) continue;
    // As with the sleigh: one streak, and then it stays where it ended, out of sight, till the next
    // round. So between streaks nothing changes, and the sky isn't painted for it.
    star.run(
      loop(keyframes, ms: shootingEveryMs),
      KeyframesParams(
        stops: [
          const Keyframe(at: 120, to: {'opacity': 1}),
          const Keyframe(
            at: _streakMs * 0.45,
            to: {'tail': 1},
            ease: Eases.sineOut,
          ),
          Keyframe(
            at: _streakMs,
            to: {'x': to.x, 'y': to.y, 'opacity': 0, 'tail': 0.5},
            ease: Eases.sineIn,
          ),
        ],
      ),
      at: now + at,
      time: time,
    );
  }
  return const {};
}
