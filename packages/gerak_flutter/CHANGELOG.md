## Unreleased

- Fixed: an app with `SteadyBinding` or `SteadyFrames` stuttered for about a second after each touch on phones with HyperOS.
  They make the app's main thread real-time then, and Linux leaves such a thread on a slow core, where a frame took up to
  five times as long. Each frame now gives that class back. In the shop's swipes, on a Poco X6, 4 to 6% of the pictures
  come at uneven times, in place of 44 to 53%.
- `SteadyFrames`, and so `SteadyBinding`, holds a picture that is done early until its turn on a 120 Hz screen. Before, the
  screen showed light pictures a refresh too soon and heavier ones not, so they stayed for 8, 17 or 25 ms. In the shop's
  swipes, on a Poco X6, under 1% come at uneven times, in place of 4 to 7%. A picture comes up to 8 ms later for it.
  `FrameLog` gives that wait as `held` and leaves it out of `ui` and `send`. The mixin now needs a `RendererBinding`, which
  every app's binding is.
- `Rimmed` shows a cut-out picture with a rim round it and a soft shadow under both, like a sticker. Both are drawn once
  and kept with `AsPicture`, so it costs no more in a frame than the picture alone. On a phone, four large ones drawn as
  copies made 32% of the frames late, and with `Rimmed` none.
- An item of `GerakPresence` or `SliverGerakPresence` that comes back while it leaves turns round where it is, at the speed
  it had, on the same node and in the same widget, so what the widget remembers lives on. Before, it was made anew at
  rest. A returning row of `SliverGerakPresence` also keeps its place among the rows that still leave.
- `SignalListenable`, several signals of an engine as one `Listenable`, for a painter's `repaint:` or a `ListenableBuilder`.
- `Painted` paints with the numbers of a `GerakNode` and `Posed` builds from what it picks of a pose, both only when
  something they show has changed. `GerakNode.numbers` tells of the same, `GerakNode.read(key)` has an answer for a number
  that was never written, and `transformKeys` is exported.
- `checkScene` also follows the numbers that only a painter or a builder shows and reports their jumps, by the range each
  covers; `allowNumberJumps` names those that may. It waits for them too before it ends.
- `checkScene(checkRepaints: true)` holds the page against the same page built and painted anew after every step, and
  reports what still showed something old (`OldPictureFinding`).
- `checkScene(checkCost: true)` finds two kinds of work that nobody sees: a widget built again frame after frame while what
  it shows stays the same (`SameBuildFinding`), and something large that is painted again and again while something lies
  over it, or nothing is on it (`HiddenPaintFinding`). Both name the place in the app's code.
- `dart run gerak_flutter:phone phone.json` taps through an installed Android app and makes one table of what
  `FrameLog.printJson` wrote: late frames, and the time between frames, on the UI thread and on the GPU. Several builds, or
  settings of one build, run in turns (A B A B) and are compared: a way is better only when every start of it is. It checks
  before each touch that the app is in front, and leaves the phone alone when it isn't. For each step with a `name` it also
  says what the screen really showed: pictures a second, and how many of them stayed too briefly or too long.
- `renderReel(against:)` compares each frame, pixel for pixel, with a folder of approved pictures. `pictureDifferences` in the
  report says what differs, and `diffSheet` shows it: as approved, as now, and where. `flutter test --update-goldens` approves.
- `HeldClock` stands still until `forward(ms)` moves it on, for pictures of an app that runs, taken step by step.
- `renderReel` with a `sheet:` and a single frame no longer fails.
- `package:gerak_flutter/theater.dart`, a library of its own: `GerakTheater` shows a screen with several states as a list of
  `Prop`s, each with a place in every state. What moves paints and builds nothing, what leaves stays until it is gone, and
  what is called back keeps its widget's state. `Shared` holds numbers with a place in every state and nothing to show.
- `FrameLog.change` follows a change of state and then, as a stretch of its own, what is still drawn when everything should
  stand still. `FrameReport` counts the late frames and has the middle, the slowest tenth and the slowest of the gaps and
  of both threads. `FrameLog.printJson` prints each report as JSON for a program that reads the phone's log, and `counters:`
  adds what no frame time shows, such as the pictures a 3D scene skipped.
- Fixed: a `Snapshot` kept an old picture when something behind a `RepaintBoundary` inside its child was painted again, as
  every row of a list is, and when it was given another `image`, `oversample` or `bleed`.
- Fixed: an `EasedValue` under reduced motion ran a blend of 1 ms. It now goes there at once.
- Changed: a `switch` over every `SceneFinding` needs `OldPictureFinding`, `SameBuildFinding` and `HiddenPaintFinding`.
- Fixed: a `RollingCount` that was rolling when reduced motion was switched on rolled to its end. It now rests at once.
- From gerak: `Element.stay()`, `Element.stop(waiting: true)`, `Engine.watchAny`, `jumpTo`, `EaseToParams(distance:)`, timers
  that keep time, and a fix for runs started right after a `set`.
- `Scrim` draws a dimming backdrop from a `GerakNode`'s opacity inside its own `RepaintBoundary`, with 8-bit alpha
  quantisation, zero widget rebuilds, zero `OpacityLayer`, and `onTap` / `absorbPointers` gated on `hiddenBelow`.
- `Moved(repaintBoundary: true)` now isolates both the enclosing parent boundary and its child while preserving
  hit-testing outside layout bounds.
- `AsPicture` draws its child as a picture while a node fades or scales (`scaleX`/`scaleY` != 1, returning live at
  scale 1), or all the time for something around it to scale. Added per-side `bleedInsets`, `FadesApart` for splitting
  parts of a fade, and `RenderAsPicture.opacity` tracking in `checkScene`. `checkCost` reports an `AsPicture` without a
  node that is taken again with nothing changed.
- `selfFade` on `GerakPresence` and `SliverGerakPresence`, for fading list items via `AsPicture` without an
  `OpacityLayer` per item.
- `RollingCount` and `SwapText(enter: false)` now allocate roll-out and split-letter elements lazily on first change,
  cutting initial engine elements when screens mount.
- Fixed: `EdgeSwipe` now uses `MediaQuery.systemGestureInsetsOf` and `MediaQuery.sizeOf` instead of `MediaQuery.of`,
  so keyboard `viewInsets` animations no longer rebuild covered routes.
- `RepaintTracker`, `repaintBoundaryOf`, and `fractionalOpacityLayerCount` in `package:gerak_flutter/testing.dart` for
  smoothness regression tests.
- `SteadyBinding`, and the mixin `SteadyFrames` for a binding of your own, hold an app to an even 60 frames a second on
  an Android screen that runs at 120.
- Fixed: under `SteadyFrames`, a frame that took about 1 ms too long cost the next one a whole turn. The next one now
  begins right after it, and the motion goes on evenly.
- `FrameNote.since`, and with it the gaps and the slow frames that `FrameLog` reports, goes by the frames' time stamps
  instead of their vsyncs, so that a frame which makes up for a long one isn't reported as late.
- `SpriteWriter`, a canvas writer that draws many nodes from one image in a single call.
- `GerakStage(history:)` for an engine that can be rewound: `Engine.rewindTo` shows any moment of its last seconds, and
  `resume` goes on from there. On such an engine a node taken out hides at once, but `GerakNode.onRemoved` waits until no
  rewind can bring it back, so keep `GerakPresence` and `GerakReorder` on an engine without a history.
- From gerak, which this package exports: `PausableTime.setRate` for slow motion, and fixes to runs and `follow` on a paused
  time and to a `loop` under reduced motion. gerak's own changelog has them all, with `carrySpeed` in
  `package:gerak/moves.dart`.
- Changed: a `switch` over every kind of `Call` needs `RateCall`, `RewindCall` and `ResumeCall`, and a class of your own that
  implements `Engine` or `PausableTime` needs their new members.
- `GerakStage` and `GerakStageScope`.
- `GerakPresence`, `SliverGerakPresence` and `GerakReorder`. `onReorder` may return a `Future` when the app
  saves before it changes its list.
- `MorphBox`, container transform flights (`morph: true`) and flights that can be retargeted.
- `RouteMotion` transitions for `GerakPageRoute`. The cupertino page stays under the finger on a swipe back.
- Overscroll, `scrollSpeed`, `nestedScrollValue`, reversed scroll views and `CollapsingHeader`.
- Reduced motion with `GerakMotionScope`; route flights no longer travel under it.
- `PauseWhenHidden`, `GerakTickerScope` and `GerakHapticCueSink`.
- Fixed: with reduced motion `relayout` left elements drawn at their old places, and removing an item from a
  `GerakReorder` used a disposed node.
- Fixed: a touch handled just before a frame pushed that frame's time past its vsync, so motion under a
  finger stepped unevenly.
- `GerakReorder` calls `onReorder` at the drop, while the item still glides into its slot, so leaving the page
  right after a drop keeps the move.
- `GerakPageRoute` holds a transition up over a slow frame instead of letting it jump, opening, closing and on the way
  (`waitsForPage`). A widget test that pumps a transition in long steps now needs short ones.
- Changed: `RouteMotion.fadeThrough` keeps the page at its size. Pass `scaleFrom: 0.92` for the old look.
- Changed: `RouteMotion.sharedAxisScaled` and `predictiveBack` move a still picture of the page, so its text isn't drawn
  again at every size, and what moves inside waits for the end. Pass `live: true` to keep the page live.
- `veil:` on `RouteMotion.sharedAxis`, `sharedAxisScaled` and `fadeThrough`, and `PageVeil`, fade a page by drawing its
  flat colour over it, with no layer.
- `RouteMotion` transitions draw a page that shows later once as they set off, too faint to see.
- `FrameLog` reports each page transition's slow frames, and `FrameLogBinding` times their parts.
- `checkCost` reports large text that one move draws at many sizes, also when that text has left the screen by the end.
- `checkCost` reports a `Snapshot` whose picture is taken again with nothing changed, and no longer counts a fade on
  a page that an opaque route covers.
- `SheetCascade` follows the engine's reduced motion unless `calm` is given.
- Fixed: a disposed `Timeline` left its inner engine undisposed.
- `FrameLog` no longer counts a gap in which no frame was asked for as slow, and sums up the middle of each motion in a
  line of its own (`FrameReport.middle`, `FrameNote.idle`).
- A `{"calm": true}` step in a scene script switches reduced motion on or off while the scene runs.
- `checkScene` reports a move that stops returning a key it returned before (`DroppedKeysFinding`, `allowDroppedKeys`). A
  `switch` over every `SceneFinding` or `SceneStep` needs a case for the new one.
- `ReorderItemContext.shownIndex`, the place a row is shown at during a drag.
- `GerakInspector`, `GerakPerfOverlay`, and `calm`, `checkCost` and `fling` in `checkScene`.

## 0.0.1

* TODO: Describe initial release.
