# helix

A list builder on a 3D helix for gerak_flutter. Drag, fling or scroll to turn the helix, tap a card
to bring it to the front, or press Tour to spin one full turn on a timeline you can scrub.

## How it is split

- `lib/src/domain/`: plain Dart, no Flutter. `HelixGeometry` says where an item sits for a given
  spin: on a helix of a set radius, one step of degrees and one rise of pixels per item, leaned back
  by a tilt, turned to face out, larger at the front and faded toward the ends. The states
  (`Browsing`, `Touring`), the events (`DragBy`, `Release`, `Focus`, `StepBy`, `ToggleTour`) and
  `transition(state, event)`, a pure state machine that returns the next state and the effect to
  show (`SpinTo`, `Picked`, `TourStarted`, `TourEnded`, `Unchanged`). Drags may overshoot the ends a
  little; a release coasts and snaps to the nearest item.
- `lib/src/state/helix_controller.dart`: a `ChangeNotifier` that holds the state, steps the machine
  for each user action, hands the effect to a `HelixMotion`, and notifies when the focused item or
  the mode changes. It knows nothing about gerak.
- `lib/src/motion/`: `HelixStage` owns the engine. The spin is a gerak value with `smooth` after it,
  and each card runs `onHelix` with `time:` set to the smoothed spin, so a card's pose is a pure
  function of where the helix is. Only the cards within reach of the front are built, as
  `ListView.builder` does, and they come and go as the helix turns. A picked card also gets a `kick`
  on its own lane. `TourStage` builds the tour as a looping `createTimeline`. `MotionGroup` plays
  each effect on both.
- `lib/src/ui/`: widgets only. `CardLayer` puts the cards in one `Perspective` inside a `DepthStack`,
  so nearer cards paint over farther ones as they pass. `BrowseScene` takes the drags, scrolls and
  taps, `TourScene` shows the tour, `TourBar` puts the `Scrubber` under it, and `Controls` has
  Previous, Next and Tour. Each card is drawn by the `HelixItemBuilder` you give the app; the
  default, `CardFace`, is a Material `Card` (from `material_ui`), and any widget works there.
- `lib/app.dart`: wires it with provider over a dark `MaterialApp`: `HelixApp(count:, itemBuilder:)`.

## Run

```sh
flutter pub get
flutter run -d windows   # or chrome, or an Android device
flutter test
```

## Tests

- `test/domain/`: the helix geometry and every transition of the machine.
- `test/state/helix_controller_test.dart`: the controller with a recording `HelixMotion`.
- `test/motion/`: which cards `HelixStage` builds as the spin moves, and the tour's timeline.
- `test/widget_test.dart`: the whole app: Next, a fling, a tap on a card, and the tour with its
  scrubber.
