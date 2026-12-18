// Frame cost of gerak's draw for a shop-like page: run with
//   dart run benchmark/draw_benchmark.dart
// or, closer to an app's AOT build,
//   dart compile exe benchmark/draw_benchmark.dart -o draw_benchmark.exe
import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

final class _Node {
  final int i;
  _Node(this.i);
}

final class _QuietWriter extends Writer<_Node> {
  double sink = 0;

  @override
  void write(_Node node, Pose pose) {
    // Reads the pose the way a real writer does, so the work is not skipped.
    for (final value in pose.values) {
      sink += value;
    }
  }

  @override
  void detach(_Node node, {bool keep = false}) {}
}

/// A page like the shop's front: [flakes] snowflakes each falling on a loop on a pausable time
/// with a drift lane added, [cards] elements fading and drifting with a page value, and [idles]
/// elements on a plain looping ease.
({Engine<_Node> engine, ManualClock clock, Value page}) _page({
  int flakes = 48,
  int cards = 6,
  int idles = 8,
  int waits = 2,
}) {
  final clock = ManualClock(0);
  final engine = createEngine(clock: clock, writer: _QuietWriter());
  final time = engine.pausableTime();
  final page = engine.value(0);
  final pageSmooth = engine.smooth(page);
  var n = 0;
  final random = math.Random(7);
  for (var i = 0; i < flakes; i++) {
    final fall = 7000 + random.nextDouble() * 9000;
    final flake = engine.element(_Node(n++), {
      'x': random.nextDouble() * 400,
      'y': -12,
      'scale': 1,
    });
    flake.run(
      loop(easeTo, ms: fall),
      EaseToParams(to: const {'y': 912}, ms: fall, ease: Eases.linear),
      at: -random.nextDouble() * fall,
      time: time,
    );
    flake
      ..lane('drift', mode: LaneMode.add, order: 1)
      ..run(
        oscillate,
        OscillateParams(
          by: {'x': 6 + random.nextDouble() * 12},
          ms: 2800 + random.nextDouble() * 3200,
          phase: random.nextDouble(),
        ),
        lane: 'drift',
        time: time,
      );
  }
  for (var i = 0; i < cards; i++) {
    final card = engine.element(_Node(n++), {'opacity': 1, 'x': 0, 'scale': 1});
    card.run(
      scrub(keyframes, ms: 1),
      KeyframesParams(
        stops: [
          Keyframe(
            at: i.toDouble(),
            to: const {'opacity': 0.4, 'x': -40, 'scale': 0.9},
          ),
          Keyframe(at: i + 1.0, to: const {'opacity': 1, 'x': 0, 'scale': 1}),
          Keyframe(
            at: i + 2.0,
            to: const {'opacity': 0.4, 'x': 40, 'scale': 0.9},
          ),
        ],
      ),
      time: pageSmooth,
    );
  }
  // Like the sleigh and the shooting star: a loop whose move ends early, then waits.
  for (var i = 0; i < waits; i++) {
    final waiting = engine.element(_Node(n++), {'x': 0, 'y': 0, 'opacity': 0});
    waiting.run(
      loop(keyframes, ms: 36000),
      KeyframesParams(
        stops: [
          for (var k = 0; k < 15; k++)
            Keyframe(
              at: 500.0 + k * 400,
              to: {'x': k * 10.0, 'y': k * 5.0, 'opacity': k.isEven ? 1 : 0},
            ),
        ],
      ),
      at: -9000.0 * i,
    );
  }
  for (var i = 0; i < idles; i++) {
    final idle = engine.element(_Node(n++), {'rotate': 0, 'y': 0});
    idle.run(
      loop(easeTo, ms: 1800 + i * 100.0),
      EaseToParams(to: const {'rotate': 8, 'y': -4}, ms: 900 + i * 50.0),
    );
  }
  return (engine: engine, clock: clock, page: page);
}

double _run(int frames, {bool swipe = false}) {
  final p = _page();
  p.clock.step(16);
  final watch = Stopwatch()..start();
  for (var f = 0; f < frames; f++) {
    // A swipe moves the page value every 30 frames.
    if (swipe && f % 30 == 0) p.page.set((f ~/ 30) % 6 + 1.0);
    p.clock.step(1000 / 60);
  }
  return watch.elapsedMicroseconds / frames;
}

void main(List<String> args) {
  // A first argument repeats the rounds, to give a profiler time to sample.
  final repeat = args.isEmpty ? 1 : int.parse(args.first);
  const frames = 1200;
  for (final swipe in [false, true]) {
    _run(frames, swipe: swipe); // warm up
    final rounds = [
      for (var r = 0; r < 7 * repeat; r++) _run(frames, swipe: swipe),
    ]..sort();
    print(
      '${swipe ? 'swipe' : 'rest '}: median ${rounds[rounds.length ~/ 2].toStringAsFixed(1)} us/frame, '
      'best ${rounds.first.toStringAsFixed(1)} us/frame',
    );
  }
}
