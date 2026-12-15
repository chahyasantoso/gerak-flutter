# stickman_scene

gerak's stickman-scene web example in Flutter: a 5.6 second scene that loops. A stickman walks in
on a night grid, crouches and leaps through a glowing portal with a full flip, tracing his arc. At
the top of the leap the portal wipes open to a golden sunset; he lands in a squash and a puff of
dust, and waves while a comet rides a ribbon across the sky. Then a curtain sweeps across, and
under it every part goes back to how the scene starts, so the loop joins with no jump.

The scene is built on a gerak `Timeline`, so the `Scrubber` under it can pause it and drag through
it, and any time shows the same frame however it was reached. Tap the frame to play or pause.
Restart plays it again from the start. With reduced motion it shows one still frame: him waving on
the sunset, the ribbon drawn.

He is a rig of nested `Moved` widgets (hip, torso, head, scarf, thighs, shins, arms and forearms),
each turning about its own joint. The walk is a set of small moves on its own lane, the arcs are
SVG paths drawn by a `draw` share, and the comet rides the ribbon with `along`, facing along it.

## How it is split

- `lib/src/domain/`: plain Dart, no Flutter. `scene_script.dart` holds the words, the paths and the
  timing (the cycle, when each beat starts, when the curtain covers and reveals, the still frame)
  and `beatAt(ms)`. The state (`SceneState`: the beat showing, playing, loops, reduced motion), the
  events (`Started`, `PlayToggled`, `Restarted`, `TimeShown`) and `transition(state, event)`, a pure
  state machine that returns the next state and the effect to show (`Play`, `Pause`, `Seek`,
  `Unchanged`). A time shown from the curtain back into the walk while playing counts a loop.
- `lib/src/state/scene_controller.dart`: a `ChangeNotifier` that holds the state, steps the machine,
  hands each effect to a `SceneMotion` and notifies only when the state changed. It knows nothing
  about gerak.
- `lib/src/motion/`: `SceneParts` and `StickmanParts` (one node per part, kept across the timeline's
  builds), `stickman_moves.dart` (the walk, the wave and the portal's pulse as custom moves),
  `buildCycle` (the web scene's beats and timings, at scene time 0) and `SceneStage`, which owns the
  looping timeline, plays the effects and reports every time the timeline shows back to the
  controller.
- `lib/src/ui/`: widgets only, no Material. `ScenePage` (the frame scaled to fit, the scrubber, the
  beat line and Restart), `SceneFrame` (the 960 x 540 layout, each part in a `Moved`) and the parts:
  the two scenes, the stickman and the strokes.
- `lib/app.dart`: wires it with provider.

## Run

```sh
flutter pub get
flutter run -d windows   # or chrome, or an Android device
flutter test
```

## Tests

- `test/domain/scene_machine_test.dart`: the beats, the script's timing, and every transition.
- `test/state/scene_controller_test.dart`: the controller with a recording `SceneMotion`.
- `test/motion/scene_stage_test.dart`: the timeline on a manual clock: the bare start, the walk, the
  crouch and leap with its flip, the wipe, the landing dust, the still frame, the comet on the
  ribbon, everything reset under the curtain, and the same poses played or seeked.
- `test/widget_test.dart`: the whole app: the beats, looping, tap to pause, the scrubber's pause,
  restart, reduced motion, tiny windows, and a scene check over a full loop, seam included.
