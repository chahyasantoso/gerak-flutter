# reel

gerak's reel web example in Flutter: a 3.4 second title piece made to be rendered. The letters of
"gerak" arc down one after another and wobble as they land, a bar grows under them, and a dot
springs in and hops. It plays once on a `Timeline`, with a `Scrubber` to pause it and drag through
it. Tap the frame to pause or play, and Replay to start over.

## Render it

```sh
flutter test tool/render_reel_test.dart
```

This writes 30 fps PNG frames, a contact sheet and an MP4 (when ffmpeg is on the PATH) to
`build/reel/`, then renders a second time and checks every frame matches. The piece is built on the
timeline's own clock, so any frame is the same however it was reached, and both renders agree.

## How it is split

- `lib/src/domain/`: plain Dart, no Flutter. `reel_script.dart` holds the word and every timing. The
  state (`ReelState`: playing, finished), the events (`Started`, `PlayToggled`, `Replayed`,
  `TimeShown`) and `transition(state, event)`, a pure state machine that returns the next state and
  the effect to show (`Play`, `Pause`, `Seek`).
- `lib/src/state/reel_controller.dart`: a `ChangeNotifier` that steps the machine and hands each
  effect to a `ReelMotion`. It knows nothing about gerak.
- `lib/src/motion/`: `reel_piece.dart` schedules the piece with the web reel's moves (`arc`,
  `easeTo`, `kick` on a `settle` lane, `springTo`, a `hop` kick), and `reel_stage.dart` puts it on a
  timeline that plays once.
- `lib/src/ui/`: widgets only, no Material. `ReelFrame` is the 640 x 360 frame, and `ReelPage` fits
  it to the window with the scrubber and a status line under it.
- `lib/app.dart`: wires it with provider. Reduced motion (from the platform, or passed in) shows the
  last frame, still.

## Run

```sh
flutter pub get
flutter run -d windows   # or chrome, or an Android device
flutter test
```
