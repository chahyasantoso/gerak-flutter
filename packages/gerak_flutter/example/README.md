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
  turns each effect into moves (arc in, crumbs and throw out, spring the lid).
- `lib/src/ui/`: widgets only. `Controls` watches the controller, `Scene` watches the stage, and the
  parts (`Glass`, `Lid`, `CookieFace`, `PillButton`) are plain stateless widgets. Colours live in
  `Palette`, sizes in `SceneGeometry`.
- `lib/app.dart`: wires it with provider: one seeded random stream, then `JarStage`, then
  `JarController` over it.

## Tests

- `test/domain/jar_machine_test.dart`: every transition of the machine.
- `test/state/jar_controller_test.dart`: the controller with a recording `JarMotion`.
- `test/widget_test.dart`: the whole app, tapping the buttons and checking the poses.
