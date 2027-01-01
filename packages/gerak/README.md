# gerak

A deterministic motion engine for Dart. The app adds, changes and removes movements on its
elements, and gerak keeps the motion continuous, combined, timed and repeatable: the same calls at
the same times always give the same frames, whatever the frame rate.

This is the pure Dart core, with no Flutter import. For widgets and canvases, use
[`gerak_flutter`](../gerak_flutter); for real 3D, [`gerak_scene`](../gerak_scene). The full guide
is [`doc/guide.md`](doc/guide.md).

## Features

- **Elements and runs:** an element holds a rest pose (a map of numbers such as `x`, `scale` or
  `opacity`); `element.run(move, params)` starts a movement on it and returns a run you can change
  or stop. A new run starts from where the element is, at the speed it has, so motion never jumps.
- **Lanes:** each element has lanes that replace or add. A spring on the base lane and a shake on
  an add lane combine; a hover on a replace lane with a higher order takes over, and `release`
  hands back smoothly.
- **Moves:** `springTo`, `kick`, `shift`, `easeTo`, `arc`, `throwOut`, `keyframes`, `follow`,
  `oscillate`, `decay`, `snapTo`, `along` a `path`, and the wrappers `loop`, `scrub`, `stepped`, `carrySpeed` and `stagger`. A move
  is a pure function of time, so you can write your own with `Move`.
- **Values:** `engine.value` for input such as a slider or the pointer, `engine.smooth` to follow
  it on a spring, `watch` and `cross` to react to it, and `derive` for an element whose pose comes
  from other elements. `engine.pausableTime` is a time to run ambient motion on, which pauses
  where it is and goes on from there, and can run slower.
- **Rewind:** an engine made with a `history` shows its last seconds again with `rewindTo`, at any
  speed, and goes on from the moment you stop at.
- **Springs by feel:** `SpringOptions.feel(ms:, bounce:)`, and the ready springs in `GerakMotion`.
- **Flings and cues:** `value.flingTo` coasts or snaps after a drag, `run.lands` says when a run
  ends, and `engine.cue` fires a named event there.
- **Reduced motion:** one `MotionPolicy` per engine, which every built-in move and a replay honour.
- **Timeline:** `createTimeline` builds a scene once and plays, pauses, seeks and loops it, giving
  the same frame at a time however it was reached.
- **States:** `package:gerak/theater.dart` brings everything on a screen to its place in the state the app is in, from
  wherever it is, and `checkStates` tries every state after every other.
- **Rig:** `package:gerak/rig.dart` chains joints with forward kinematics and two-bone IK.
- **Tools:** `package:gerak/tools.dart` records and replays calls, finds jumps, and runs the
  motion check (`checkMotion`), which plays a script and reports what moved wrongly.
- **Command line:** `dart run gerak:check`, `dart run gerak:docs <name>` and
  `dart run gerak:skills`, for agents working with gerak.

## Getting started

gerak isn't on pub.dev yet. Clone [gerak-flutter](https://github.com/chahyasantoso/gerak-flutter)
and add it by path:

```yaml
dependencies:
  gerak:
    path: ../gerak-flutter/packages/gerak
```

## Usage

The engine needs a clock and a writer. The writer puts each pose where it shows: a widget, a
canvas, a 3D node, or here, the console. `ManualClock` moves time by hand, as a test would.

```dart
// A card springs to the right, gets a shake on an add lane that fades out, and is read at fixed times on a
// manual clock: the same calls always give the same frames.
import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

/// Prints each pose it is given.
final class PrintWriter extends Writer<String> {
  final Clock clock;
  PrintWriter(this.clock);

  @override
  void write(String node, Pose pose) => print(
    '${clock.now().toStringAsFixed(0).padLeft(4)} ms  $node  '
    'x ${pose['x']!.toStringAsFixed(1)}  y ${pose['y']!.toStringAsFixed(1)}',
  );

  @override
  void detach(String node, {bool keep = false}) {}
}

void main() {
  final clock = ManualClock();
  final engine = createEngine<String>(clock: clock, writer: PrintWriter(clock));

  final card = engine.element('card', const {'x': 0, 'y': 0});
  card.lane('shake', mode: LaneMode.add);

  card.run(springTo, const SpringToParams(to: {'x': 200}));
  card.run(
    oscillate,
    const OscillateParams(by: {'y': 6}, ms: 160),
    lane: 'shake',
    at: 200,
  );
  // The shake fades out over 200 ms from 600 ms; the spring carries on underneath.
  card.release('shake', ms: 200, at: 600);

  for (var t = 0; t < 12; t++) {
    clock.step(100);
  }
}
```

This is [`example/gerak_example.dart`](example/gerak_example.dart). Run it with
`dart run example/gerak_example.dart`: the card springs to 200 and wobbles from 200 ms, and the
wobble fades out from 600 ms while the spring carries on.

## Libraries

| Import | What it gives |
| --- | --- |
| `package:gerak/gerak.dart` | the engine, elements, lanes, values, the timeline and `ManualClock` |
| `package:gerak/moves.dart` | the moves and their params, eases and the path reader |
| `package:gerak/rig.dart` | joint chains with FK and two-bone IK |
| `package:gerak/theater.dart` | where each thing is in each state of a screen, and how it gets there |
| `package:gerak/tools.dart` | record, replay, jumps, the motion check and doc lookup |
| `package:gerak/cli.dart` | the commands behind `dart run gerak:...` |

## Tests

```sh
dart pub get
dart test
```

`benchmark/draw_benchmark.dart` times a frame of a shop-like page: snow, cards on a smoothed value and
loops that wait. Compile it to measure what an app's release build pays:

```sh
dart compile exe benchmark/draw_benchmark.dart -o draw_benchmark.exe
./draw_benchmark.exe
```

## License

MIT. A port of [gerak](https://github.com/chahyasantoso/gerak).
