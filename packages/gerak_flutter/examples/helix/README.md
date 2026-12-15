# helix

A list builder on a 3D helix for gerak_flutter. Drag, fling or scroll to turn the helix, tap a card
to bring it to the front, or press Tour to spin one full turn on a timeline you can scrub. The cards
are bent round the helix by default; the Flat switch shows them as flat panels.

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
- `lib/src/ui/curved/`: the bent cards. Each card is still a normal widget, built and laid out at
  its own size inside a `Snapshot` that keeps it hidden and takes a picture of it, again only when
  the card repaints. `CurvedCardLayer` draws each picture with `Canvas.drawVertices` on a
  `BentMesh`, a grid wrapped round a cylinder of the helix's radius, through the same perspective
  and pose a flat card gets, far to near. The picture reaches 16 px past the card so its shadow
  bends with it. A pointer going down on a bent card is traced back through the mesh to the spot on
  the real card and handed to its widgets there, so `onTap` and other gestures still work. Screen
  readers get one button per card. `HelixCards` picks the flat or bent layer from `CardShapeChoice`.
- `lib/app.dart`: wires it with provider over a dark `MaterialApp`: `HelixApp(count:, itemBuilder:, shape:)`.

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
- `test/ui/`: the bent mesh's math (flat at a huge radius, edges wrapping back, a screen point traced
  back to its spot) and the snapshot (a picture taken, again only on a repaint, no taps of its own).
- `test/widget_test.dart`: the whole app, flat and bent: Next, a fling, a tap on a card traced
  through the curve, the Flat and Curved switch, and the tour with its scrubber.

## Limits of the bent cards

- Only a pointer going down is traced through the curve, and the moves and ups that follow go to the
  same card. Hover and mouse-region effects inside a card don't reach it.
- A card that animates by itself is pictured again every frame it repaints, which costs more than a
  flat card.
- In `flutter test`, Material shadows draw solid black, flat or bent; on a device they blur.
