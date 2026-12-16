# Timelines, scrubbing and reels

A timeline is a scene that plays, pauses, loops and seeks, with the same poses at a given time however it got
there.

```dart
final timeline = createTimeline<GerakNode>(
  clock: FrameClock(),
  writer: WidgetWriter(),
  ms: 4000,
  loop: true,
  build: (engine) {
    // Runs on a fresh engine at scene time 0; schedule every run with `at:`.
    engine.element(card, const {'x': 0}).run(springTo, SpringToParams(to: {'x': 180}), at: 500);
  },
);
Scrubber(timeline: timeline) // play and pause, a track to drag, the time in ms
```

- `build` must give the whole scene from time 0: no state carried between builds, no `DateTime.now()`. Seeking
  rebuilds and plays forward on numbers, so a scene that depends on anything else jumps when scrubbed.
- `timeline.poses()` and `timeline.cuts()` read the current build's last poses, for tests.
- Call `timeline.dispose()` when the widget that owns it goes.

## A reel (video)

Render the scene frame by frame inside `flutter test` with `renderReel` from `package:gerak_flutter/testing.dart`:
it pumps the app on the test's fake clock, writes `frame-00000.png` and on, joins them into an MP4 with ffmpeg when
asked, and with `verify: true` renders twice and reports any frame that differs. A reel that differs between renders
has motion that depends on something other than time. To film an app being used, pass a `SceneScript` as
`script` instead of `ms`: its taps and drags play at their frames. Open the sheet it writes before calling the
reel done.

Look up: `createTimeline`, `Timeline`, `Scrubber`, `stagger`, `keyframes`, `renderReel`.
