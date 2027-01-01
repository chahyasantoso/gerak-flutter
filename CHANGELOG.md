# Changelog

What changed in the whole repository, newest first: the packages, the examples and the project itself. For every change to a
package's own code, see the changelogs of [gerak](packages/gerak/CHANGELOG.md) and
[gerak_flutter](packages/gerak_flutter/CHANGELOG.md). Nothing is on pub.dev yet, so the entries go by date.

## Unreleased

- **gerak_flutter, fixed:** some phones kept an app on their slow cores for about a second after each touch. `SteadyBinding` now
  prevents that: in the shop's swipes on a Poco X6, 4 to 6% of the pictures come at uneven times, in place of 44 to 53%.
- **gerak_flutter:** `SteadyBinding` shows pictures at even times on a 120 Hz screen: one that is done early waits for its turn.
  In the shop's swipes on a Poco X6, under 1% still come at uneven times, in place of 4 to 7%.
- **Shop:** each toy has two materials, its paint and one palette for its other colours, so a toy that stands still is drawn
  in two pieces instead of up to four. They look as they did.
- **gerak_flutter:** `Rimmed` shows a cut-out picture with a rim and a soft shadow, like a sticker. Both are drawn once and
  kept, so it costs no more in a frame than the picture alone.
- **gerak_scene:** `cameraOnPart` and `partInWholeDots` draw only the part of a page that a 3D model fills, with the same
  picture, so the graphics chip has less to do.
- **gerak:** `Element.stay()` calls an exit off and `Element.stop(waiting: true)` drops the runs that have not begun, for
  taps that come faster than the motion. `GerakPresence` and `SliverGerakPresence` use it: an item that comes back while it
  leaves turns round where it is, in the same widget.
- **gerak, fixed:** a run started right after a `set` took the jump for speed, and a smoothed value set twice at one moment
  lost a jump.
- **gerak:** `Engine.watchAny` and, in gerak_flutter, `SignalListenable` for what follows several values; `jumpTo` for a jump
  that comes later; `EaseToParams(distance:)` for a pace in place of a duration. What `Engine.after` starts now begins when
  it was due.
- **gerak:** `package:gerak/theater.dart` says where each thing is in each state of a screen and brings it there, and
  `checkStates` tries every state after every other, also interrupted.
- **gerak, fixed:** an app that used the theater could not be compiled for the web.
- **gerak_flutter:** `dart run gerak_flutter:phone phone.json` measures an app on a real Android phone: it starts it, taps through
  it, and makes one table of what its `FrameLog` reports and one of what the screen really showed. Several ways to run it are
  compared in turns. The shop has a `phone.json`.
- **gerak_flutter:** `renderReel(against:)` finds a change of one pixel against approved pictures, and shows where on a sheet.
  `HeldClock` lets a program outside step a running app through its motion.
- **gerak_flutter:** `GerakTheater` shows such a screen as a list of props, in `package:gerak_flutter/theater.dart`. The example
  app has an order that goes through four states, and there is a new skill, `gerak-states`.
- **gerak_flutter:** `Painted` and `Posed` show the numbers of a node and do nothing while it only moves.
- **gerak_flutter:** `FrameLog.change` follows each change of state, and `printJson` and `counters:` make a table of it.
- **Checks:** `checkScene` follows numbers that only a painter shows, and `checkRepaints: true` finds what still shows
  something old. The shop's whole trip runs with it. `checkCost: true` finds what is built or painted again and again
  while nobody can see it; the shop had one of each.
- **gerak_flutter, fixed:** a `Snapshot` kept an old picture of what was painted again behind a `RepaintBoundary` inside it.
- **gerak_flutter, fixed:** a digit that was rolling when reduced motion was switched on rolled to its end.
- **Skills:** `gerak`, `gerak-check` and `gerak-app` name the traps that are left: calling a leaving element back, runs that
  wait, drags on smoothed values, numbers that only a painter reads, state that ticks, and a mouse on a web prototype.
- **Checks:** every pull request now also runs the tests of the two example apps in `packages/gerak_flutter/example` and
  `packages/gerak_scene/example`, and asks for `dart format`.
- **gerak_flutter:** `Scrim` paints a dimming backdrop from a `GerakNode`'s opacity inside its own `RepaintBoundary`,
  with 8-bit alpha quantisation, zero rebuilds, zero `OpacityLayer`, and `onTap` / `absorbPointers` gated on
  `hiddenBelow`.
- **gerak_flutter:** `Moved(repaintBoundary: true)` now isolates both the enclosing parent boundary and its child while
  preserving outside-bounds hit-testing. `AsPicture(node:)` now also draws a cached picture while `scaleX`/`scaleY`
  differs from 1 (returning live at scale 1) and adds per-side `bleedInsets`; `checkScene` tracks
  `RenderAsPicture.opacity`.
- **gerak_flutter:** `selfFade` on `GerakPresence` and `SliverGerakPresence`; lazy initial element allocation in
  `RollingCount` and `SwapText(enter: false)`; `RepaintTracker`, `repaintBoundaryOf`, and
  `fractionalOpacityLayerCount` in `package:gerak_flutter/testing.dart`.
- **gerak_flutter, fixed:** `EdgeSwipe` now uses `MediaQuery.systemGestureInsetsOf` and `MediaQuery.sizeOf` instead of
  `MediaQuery.of`, so keyboard `viewInsets` animations no longer rebuild covered routes.
- **Shop:** smoother Sack open, Checkout open, and Product open/close transitions — `Scrim` veils, `AsPicture` for
  scaling totals/icons/headers and directional `bleedInsets` on carousel cards, `Moved(repaintBoundary: true)` and
  Material button / `Hero` shuttle boundary isolation, granular `MediaQuery.*Of`, scoped `ValueNotifier` section
  staging, lazy `OrderStage`, precached resized thumbnails, sleeping background engines, and regression tests
  (`test/sack_checkout_perf_test.dart`, `test/product_perf_test.dart`).
- **Skills and docs:** `gerak`, `gerak-app`, `gerak-smooth`, `routes.md`, `lists.md`, and `doc/guide.md` updated with
  the measured smoothness patterns, `Scrim`, `Moved(repaintBoundary: true)`, `AsPicture` scaling/`bleedInsets`, and
  `RepaintTracker` / `fractionalOpacityLayerCount`.
- **gerak_flutter, fixed:** an app held to 60 frames a second by `SteadyFrames` no longer loses a whole turn when a frame
  takes a little too long. `FrameLog` goes by the frames' time stamps, so it doesn't report the frame after it as late.
- **Skills:** `gerak-smooth` also says how to find what the slow frames are busy with, and has three new pages:
  `what-costs.md`, `paint-what-changed.md` and `a-whole-hunt.md`.

Rewind, slow motion and sprites ([#40](https://github.com/chahyasantoso/gerak-flutter/pull/40)).
Where an entry came with another pull request, it says so.

- **gerak:** an engine made with a `history` can show its last seconds again with `rewindTo` and go on from any moment in them.
  `PausableTime.setRate` is slow motion for the runs on that time. `carrySpeed` has `easeTo`, `keyframes` and `along` set off
  at the speed the element has.
- **gerak, fixed:** a run started on a paused time lost its speed, `follow` on a paused time threw, a `loop` under reduced
  motion kept the engine awake, and `lands`, `settles` and cues did nothing for `keyframes` and `along`.
- **gerak, to change in an app:** a `switch` over every kind of `Call` needs `RateCall`, `RewindCall` and `ResumeCall`, and a
  class that implements `Engine` or `PausableTime` needs their new members.
- **gerak_flutter:** `SpriteWriter` draws many nodes from one image in a single call, and `GerakStage` takes a `history`.
- **gerak, fixed:** apps built on gerak compile for the web again ([#41](https://github.com/chahyasantoso/gerak-flutter/pull/41)).
- **Examples:** `motion_art`, workout artwork whose scenes react to each rep and hand one ball and one line on ([#41](https://github.com/chahyasantoso/gerak-flutter/pull/41)).
- **gerak_scene:** `SceneSpriteWriter` draws many small pictures in a 3D scene in one call, each hidden by what stands in
  front of it ([#42](https://github.com/chahyasantoso/gerak-flutter/pull/42)).
- **Shop:** the falling snow and the sparks are drawn with `SpriteWriter`, and the snow off the tree, the train's smoke and
  the digger's snow with `SceneSpriteWriter`, so the toys hide what is behind them. The sleigh and the shooting stars pass
  behind the sign and the shelf ([#42](https://github.com/chahyasantoso/gerak-flutter/pull/42)).
- **Shop:** a toy's page opens with fewer late frames, as the toy's name and price fly there as pictures instead of live
  text ([#43](https://github.com/chahyasantoso/gerak-flutter/pull/43)).
- **Shop:** a tap on the toy at the front plays it and opens its page, so the "Look closer" button is gone. As the toys are
  swiped, a toy's name fades with the rest of its text. A toy the filter hides shrinks into its plate and stays gone; it
  used to come out under the shelf and blink. The sack stands at the top right on a toy's page too, and stays there as the
  page opens ([#44](https://github.com/chahyasantoso/gerak-flutter/pull/44)).
- **Skills:** `gerak-app`, for building a whole app with gerak from the shop's lessons. `gerak-smooth` has what was measured
  on a phone on 27 December, and a tap script that checks the app is in front ([#45](https://github.com/chahyasantoso/gerak-flutter/pull/45)).
- **gerak_flutter:** `AsPicture` draws anything as a picture while it fades or changes size, and `SteadyBinding` holds
  an app to an even 60 frames a second. Both come from the shop, which now uses them in place of its own `PictureFade`,
  `TextPicture` and `SteadyFrames` ([#46](https://github.com/chahyasantoso/gerak-flutter/pull/46)).
- **Project:** GitHub analyzes and tests every package on each pull request and on main. [Ideas for what could come
  next](docs/next-ideas.md) are written down, and this changelog is new.

## 23 December 2026

- **gerak and gerak_flutter:** eight problems found in Playlift are fixed. Debug builds and `checkScene` tell of a move that
  stops returning a key, `firstLook` draws a page before it shows, and `unband` is the way back from `rubberBand` ([#39](https://github.com/chahyasantoso/gerak-flutter/pull/39)).
- **gerak_flutter:** page transitions stay steady. Zooming pages move as a picture, `veil:` fades a page without a layer, late
  frames hold a transition up instead of making it jump, and `FrameLog` reports slow frames ([#33](https://github.com/chahyasantoso/gerak-flutter/pull/33)).
- **gerak_flutter:** `GerakReorder` tells of a move at the drop, `GerakPageRoute` waits for its page to be built, and
  `checkCost` reports needless pictures ([#32](https://github.com/chahyasantoso/gerak-flutter/pull/32)).
- **gerak_flutter, fixed:** `relayout` under reduced motion, removing an item from a `GerakReorder`, uneven steps under a
  finger ([#31](https://github.com/chahyasantoso/gerak-flutter/pull/31)), and a crash in `checkCost` ([#35](https://github.com/chahyasantoso/gerak-flutter/pull/35)).
- **Skills:** `gerak-smooth`, for hunting down stutter on a phone ([#38](https://github.com/chahyasantoso/gerak-flutter/pull/38)).
- **Shop:** the sack is a full page from the right, and buttons wait while the animation they start runs ([#37](https://github.com/chahyasantoso/gerak-flutter/pull/37)). Page moves are
  lighter: fades are pictures, and nothing 3D is drawn under a sheet ([#34](https://github.com/chahyasantoso/gerak-flutter/pull/34)).

## 22 December 2026

- **gerak and gerak_flutter:** the motion and UX roadmap ([#29](https://github.com/chahyasantoso/gerak-flutter/pull/29)).
  - Gestures: springs by feel, `decay`, `snapTo`, flung and bounded values, rubber bands.
  - Lists: `GerakPresence`, `SliverGerakPresence` and `GerakReorder`.
  - Transitions: `RouteMotion` presets, `MorphBox`, flights that can change target, `CollapsingHeader`.
  - Reduced motion for a whole engine with `MotionPolicy`, and named cues, also as haptics.
  - `GerakStage`, `PauseWhenHidden`, `GerakInspector` and `GerakPerfOverlay`.
- **Shop:** a sack whose lines can be swiped away and brought back, and a checkout that stops at a step not finished ([#30](https://github.com/chahyasantoso/gerak-flutter/pull/30)).

## 21 December 2026

- **gerak_flutter:** letter motion with `SwapText` and `TypedText` ([#21](https://github.com/chahyasantoso/gerak-flutter/pull/21)), `EasedValue` and `GerakSwitcher` ([#26](https://github.com/chahyasantoso/gerak-flutter/pull/26)), `SwipeAside`
  ([#27](https://github.com/chahyasantoso/gerak-flutter/pull/27)), `Moved.mirror` ([#25](https://github.com/chahyasantoso/gerak-flutter/pull/25)), and `BentMesh` and `Snapshot` for curved cards ([#19](https://github.com/chahyasantoso/gerak-flutter/pull/19)). `Moved` no longer rebuilds for each pose,
  and `RollingCount` reuses what has not changed ([#20](https://github.com/chahyasantoso/gerak-flutter/pull/20)).
- **gerak and gerak_flutter:** `SheetCascade`, and a route that drives the app's own value ([#18](https://github.com/chahyasantoso/gerak-flutter/pull/18)). `onShown`, more room in
  `RollingCount`, and `idleInputs` ([#17](https://github.com/chahyasantoso/gerak-flutter/pull/17)). Motion inputs with types ([#24](https://github.com/chahyasantoso/gerak-flutter/pull/24)).
- **Scene check:** steadier timing, a finding for things drawn before they are moved, and names in findings ([#16](https://github.com/chahyasantoso/gerak-flutter/pull/16)).
- **gerak_scene:** moved to flutter_scene 0.25.1, whose world is right-handed: a scene written for 0.24 comes out mirrored
  until it is changed ([#28](https://github.com/chahyasantoso/gerak-flutter/pull/28)).
- **Examples:** the shop is the one complete example. `lists`, `stickman_scroll`, `landscape`, `bang_motion` and `arm` are gone
  ([#23](https://github.com/chahyasantoso/gerak-flutter/pull/23)), and the shop and the cookie jar use the new text widgets ([#22](https://github.com/chahyasantoso/gerak-flutter/pull/22)).

## 17 to 18 December 2026

- **gerak:** pausable times, `Engine.after`, `Element.set`, and much less work per frame ([#14](https://github.com/chahyasantoso/gerak-flutter/pull/14), [#15](https://github.com/chahyasantoso/gerak-flutter/pull/15)).
- **gerak_flutter:** `routeValue` and `GerakPageRoute` for motion that follows a route, fades without a layer with
  `Moved(fadeScope: true)`, and swipe gestures ([#15](https://github.com/chahyasantoso/gerak-flutter/pull/15)). `Eased`, `RollingCount` and `RouteFlight`, and scripts that type and
  long-press, from building Playlift ([#3](https://github.com/chahyasantoso/gerak-flutter/pull/3)).
- **gerak_scene:** a `visible` pose key, and no writes for what did not change.
- **Shop:** an editorial home, a loading page, launch screens and QRIS payment ([#5](https://github.com/chahyasantoso/gerak-flutter/pull/5)), then smoother on a Poco X6 ([#14](https://github.com/chahyasantoso/gerak-flutter/pull/14), [#15](https://github.com/chahyasantoso/gerak-flutter/pull/15)).
- **Project:** the examples sit in one `examples/` folder ([#4](https://github.com/chahyasantoso/gerak-flutter/pull/4)), and [a page compares gerak with plain
  Flutter](packages/gerak_flutter/doc/why-gerak.md).

## 15 to 16 December 2026

- **gerak:** the engine, moves, timeline, paths, rig and motion check, ported to Dart from the web version, with the
  `gerak:check`, `gerak:docs` and `gerak:skills` commands.
- **gerak_flutter:** the frame clock, widget and canvas writers, split text, the scrubber, scroll values, layout moves, depth,
  and the scene check and reel render.
- **gerak_scene:** a writer that moves flutter_scene nodes, and the blocks example.
- **Shop:** the Christmas toy shop, with a 3D shelf, toy pages, a gift sack, a checkout and an order page ([#1](https://github.com/chahyasantoso/gerak-flutter/pull/1)).
