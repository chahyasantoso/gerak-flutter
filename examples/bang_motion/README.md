# bang_motion

gerak's bang-motion web example in Flutter: a 4.8 second title bumper that loops. The badge drops
in and the letters of "gerak" arc in one by one and wobble as they land; an accent bar wipes across,
a dot arcs along it and hops, and three pills rise; then everything leaves in time for the loop.

Here the bumper is built on a gerak `Timeline`, so the `Scrubber` under it can pause it and drag
through it, and any time shows the same frame however it was reached. Tap the frame to play or
pause. Restart plays it again from the start. With reduced motion it shows one still frame with
everything in place.

## Render it

```sh
flutter test tool/render_bumper_test.dart
```

This writes one loop as 30 fps PNG frames, a contact sheet and an MP4 (when ffmpeg is on the PATH)
to `build/bumper/`, then renders a second time and checks every frame matches. The bumper is built
on the timeline's own clock, so any frame is the same however it was reached, and both renders agree.

## How it is split

- `lib/src/domain/`: plain Dart, no Flutter. `bumper_script.dart` holds the words and the timing
  (the cycle, when each beat starts, when each letter and pill comes in, the still frame) and
  `beatAt(ms)`. The state (`BumperState`: the beat showing, playing, loops, reduced motion), the
  events (`Started`, `PlayToggled`, `Restarted`, `TimeShown`) and `transition(state, event)`, a pure
  state machine that returns the next state and the effect to show (`Play`, `Pause`, `Seek`,
  `Unchanged`). A time shown from the exit back into the title while playing counts a loop.
- `lib/src/state/bumper_controller.dart`: a `ChangeNotifier` that holds the state, steps the machine,
  hands each effect to a `BumperMotion` and notifies only when the state changed, so a time shown
  every frame wakes the page only when the beat or the loop count moves. It knows nothing about
  gerak.
- `lib/src/motion/`: `BumperParts` (one node per part, kept across the timeline's builds),
  `buildCycle` (the web bumper's moves and timings, at scene time 0) and `BumperStage`, which owns
  the looping timeline, plays the effects and reports every time the timeline shows back to the
  controller, so the scrubber's own play, pause and drags keep the state true.
- `lib/src/ui/`: widgets only, no Material. `BumperPage` (the frame scaled to fit, the scrubber, the
  beat line and Restart), `BumperFrame` (the 960 x 540 layout, each part in a `Moved`) and the parts.
- `lib/app.dart`: wires it with provider.

## Run

```sh
flutter pub get
flutter run -d windows   # or chrome, or an Android device
flutter test
```

## Tests

- `test/domain/bumper_machine_test.dart`: the beats, the script's timing, and every transition.
- `test/state/bumper_controller_test.dart`: the controller with a recording `BumperMotion`.
- `test/motion/bumper_stage_test.dart`: the timeline on a manual clock: the rest frame, the still
  frame, letters one after another, the landing wobble, the cycle ending hidden, the same poses
  played or seeked, and pause and play.
- `test/widget_test.dart`: the whole app: beats, looping, tap to pause, the scrubber's pause,
  restart, reduced motion, a scene check over a full loop, seam included, and two renders of the
  same frames with a contact sheet.
