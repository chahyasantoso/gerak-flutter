# stickman_scroll

gerak's stickman-scroll web example in Flutter: a scroll story where a stickman walks, crouches,
leaps through a portal and lands as you scroll. Scroll back and the story plays backwards. Four
chapter cards come in as they scroll into view, and the landing chapter bumps him once. Tap him to
whip his scarf and hop him, or hover him to blend a wave over the scroll pose. A small companion
light follows him and floats.

## How it is split

- `lib/src/domain/`: plain Dart, no Flutter. `story_poses.dart` holds every scrolled pose as a pure
  function of the page's scroll share `u` (the walk, crouch, leap and landing, the legs and arms, the
  portal, horizon, sun, grid, the ribbon path and the comet riding its tip). `chapters.dart` holds the
  four chapters. The state (`StoryState`: chapters revealed, landed, hover), the events
  (`ChapterSeen`, `RigTapped`, `RigHover`, `CardHover`) and `transition(state, event)`, a pure state
  machine that returns the next state and the effect to show (`ChapterRevealed`, `Gust`,
  `RigHoverChanged`, `CardHoverChanged`, `Unchanged`).
- `lib/src/state/story_controller.dart`: a `ChangeNotifier` that holds the state, steps the machine,
  hands each effect to a `StoryMotion` and notifies only when the state changed. It knows nothing
  about gerak.
- `lib/src/motion/story_stage.dart`: the engine and every part. `followScroll` turns the
  `ScrollController` into gerak scroll values: one for the whole page, which drives every scrolled
  pose with `time: scroll.value`, and one per chapter, whose crossings report a chapter as seen from
  either side. Effects become springs, kicks on an `impact` lane and hover lanes that blend over the
  scroll pose and are released back to it.
- `lib/src/ui/`: widgets only, no Material. `StoryPage` (the scenery behind a real scroll view, the
  progress bar, and a hit box that follows the stickman so taps and hovers reach him through the
  scroll view), `Scenery`, `Stickman` and `ChapterCard`.
- `lib/app.dart`: wires it with provider. Reduced motion (from the platform, or passed in) puts the
  cards in place and leaves the scene still.

One change from the web version: the take-off squash there jumps from one scale to another at the
crouch's end. Here it eases through, so every pose is continuous in `u`, which a test checks.

## Run

```sh
flutter pub get
flutter run -d windows   # or chrome, or an Android device
flutter test
```

## Tests

- `test/domain/story_poses_test.dart`: every pose is continuous in `u` (no jumps), the beats of the
  walk, crouch and leap, and the comet sitting on the ribbon's tip.
- `test/domain/story_machine_test.dart`: every transition of the machine.
- `test/state/story_controller_test.dart`: the controller with a recording `StoryMotion`.
- `test/widget_test.dart`: the whole app: scrolling both ways, chapter reveals and the landing bump,
  tap, hover, back to top, reduced motion, and a scene check that scrolls the story and finds nothing
  drawn out of place.
