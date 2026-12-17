# landscape

gerak's landscape web example in Flutter: a sunset over hills and a lake, with a pelican cycling
along the shore. Everything moves in one 12 second loop that joins seamlessly: stars twinkle, clouds
drift and wrap round out of sight, mist sways, bamboo and lanterns sway, birds and petals cross, the
sun pulses and the lake glints. Move the pointer and the hills, mist and landmarks shift by depth. Tap
the sky and a gust runs through the bamboo, lanterns, birds and the bike. Drag over the lake and rings
spread from the pointer and fade.

## How it is split

- `lib/src/domain/`: plain Dart, no Flutter. `stage_size.dart` holds the loop length and the
  1280 x 720 stage, `scenery.dart` the seeded layout (stars, clouds, ridges, mist, bamboo, birds,
  petals, lanterns). The state (`LandscapeState`), the events (pointer moved, pressed, released) and
  `transition(state, event)`, a pure state machine that returns the next state and the effect to show
  (`Parallax`, `Ring`, `Gust`). Rings are spaced along a drag so a fast drag doesn't flood the lake.
- `lib/src/state/landscape_controller.dart`: a `ChangeNotifier` that steps the machine and hands each
  effect to a `LandscapeMotion`. It knows nothing about gerak.
- `lib/src/motion/`: `loop_moves.dart` holds every looping move, each a pure function of time, so the
  loop's last frame meets its first. `landscape_stage.dart` holds the engine and every part: parallax
  is a spring per layer scaled by its depth, a ring is a node of its own that fades out and removes
  itself, and a gust is a kick on a `gust` lane added over each part's loop.
- `lib/src/ui/`: widgets only, no Material. The sky, mountains, landmarks, lake, shore, the pelican on
  its bike and the fliers, each in its own file, and `LandscapeFrame`, which lays them out back to
  front. `LandscapePage` fits the stage to the window and reads the pointer in stage pixels.
- `lib/app.dart`: wires it with provider. Reduced motion (from the platform, or passed in) draws one
  still frame.

## Run

```sh
flutter pub get
flutter run -d windows   # or chrome, or an Android device
flutter test
```
