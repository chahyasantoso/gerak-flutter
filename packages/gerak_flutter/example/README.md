# jar

The cookie jar demo for gerak_flutter. Add cookies, take the newest out, seal the lid.

## How it is split

- `lib/src/domain/`: plain Dart, no Flutter. The jar's states (`OpenJar`, `SealedJar`), the events
  (`AddCookie`, `TakeCookie`, `ToggleLid`), and `transition(state, event)`, a pure state machine that
  returns the next state and the effect to show (`CookieAdded`, `CookieTaken`, `LidMoved`, `Unchanged`).
  `slots.dart` says where each cookie rests.
- `lib/src/state/jar_controller.dart`: a `ChangeNotifier` that holds the state, steps the machine for
  each user action, hands the effect to a `JarMotion`, and notifies. It knows nothing about gerak.
- `lib/src/motion/`: `JarMotion` is the one thing the controller needs from animation. `JarStage`
  implements it with gerak: it owns the engine, the widget and canvas writers, and the nodes, and
  turns each effect into moves (arc in, crumbs and throw out, spring the lid). `TitleStage` splits
  the title into letters that drop in, and hop in a wave when a cookie lands. `MotionGroup` plays
  each effect on both, so a new kind of motion joins without changing the others.
- `lib/src/ui/`: widgets only. `Controls` watches the controller, `Scene` watches the stage,
  `JarTitle` shows the title's `SplitText`, and the
  parts (`Glass`, `Lid`, `CookieFace`, `PillButton`) are plain stateless widgets. Colours live in
  `Palette`, sizes in `SceneGeometry`.
- `lib/app.dart`: wires it with provider: one seeded random stream, then `JarStage`, then
  `TitleStage`, `JarStage` and `JarController` over both.

## Tests

- `test/domain/jar_machine_test.dart`: every transition of the machine.
- `test/state/jar_controller_test.dart`: the controller with a recording `JarMotion`.
- `test/motion/`: the title's drop-in and wave, and `MotionGroup`.
- `test/widget_test.dart`: the whole app, tapping the buttons and checking the poses.
