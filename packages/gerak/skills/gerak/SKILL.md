---
name: gerak
description: How to make anything move with gerak in Dart and Flutter, the motion engine this project uses. Read it before writing any motion code here - a transition, a spring, a tap or drag reaction, a list whose items animate, a cover flow or helix, a 3D-looking scene, particles on a canvas, split text, a timeline with a scrubber, or a video reel - even when the request never says "gerak" or "animation". It gives the workflow, the rules that keep motion continuous and checkable, and which reference to read for the task.
---

# Making things move with gerak in Flutter

gerak moves the elements of a Flutter app or a reel. The app decides when things move; gerak keeps each motion
continuous when it starts, changes or stops, combines motions on one element, and draws the same frames for the same
calls. Most of what a motion needs already exists as an export. A helper you write yourself is code nobody checked;
the export is tested and is what the checks understand.

Packages: `package:gerak/gerak.dart` (engine, values, timeline), `package:gerak/moves.dart` (springTo, easeTo, kick,
keyframes, stagger, `along` a `path` and the rest), `package:gerak/rig.dart`, `package:gerak/tools.dart` (motion check),
and `package:gerak_flutter/gerak_flutter.dart` (FrameClock, WidgetWriter, GerakNode, Moved, FadeScope, AsPicture,
Scrim, PageVeil, CanvasWriter, DepthStack, Perspective, SplitText, Scrubber, scrollValue, routeValue, GerakPageRoute,
HandSwipe, EdgeSwipe, BackGesture, place, relayout), which also exports the core with its `Element` as `GerakElement`,
`package:gerak_flutter/theater.dart` (GerakTheater, Prop, Shared), and `package:gerak_scene/gerak_scene.dart` (SceneWriter, rigSkeleton, lensOf, pointOnPlane) for flutter_scene models.

## Workflow

1. **Read the reference for the task** (table below), then look up each export it names with
   `dart run gerak:docs <name>` (an app that depends only on gerak_flutter: `dart run gerak_flutter:docs <name>`).
   `docs` with no name lists every name; `docs Element.run` shows one member.
2. **Put the motion in its own Dart file**, as a generic function that takes a `MotionScene<N>` and returns its
   inputs: `MotionInputs jar<N>(MotionScene<N> scene)`. It makes elements with `scene.engine.element(scene.node('cookie'), rest)`
   and reads the time with `scene.engine.time().current`. Declare the inputs typed (`Input0`, `Input<double>`,
   `Input2<int, double>`) in a small class whose `inputs` getter is `inputsOf([...])`, so the app calls `jar.add()`
   and the check still gets its map by name. The file imports only `package:gerak/...`, never Flutter, so
   the same function runs in the app with real `GerakNode`s and in the check on numbers in about a second.
3. **Check the motion after each change:** `dart run gerak:check lib/motion/jar_motion.dart script.json --name jar`,
   and fix what it reports. The `gerak-check` skill says how to write the script and read the report.
4. **Wire the app:** one engine (`createEngine(clock: FrameClock(), writer: WidgetWriter())`), handed to the motion
   with `motionScene(engine, (name, props) => GerakNode(name: name))`; each moving widget wrapped in
   `Moved(node: ..., child: ...)`; the app's taps, drags and state changes calling the motion's inputs with plain
   numbers. Keep the engine and the inputs in the state layer (a ChangeNotifier, a controller), not in `build`.
5. **Look once it moves right:** one scene check with `frame` steps and a contact sheet
   (`checkScene` from `package:gerak_flutter/testing.dart` in a `flutter test`), or for a reel `renderReel` with
   `verify: true` and a sheet. Then open the sheet. Write no other golden test or frame-by-frame probe: the checks
   already pump the app on the test's fake clock and read every `Moved`.

## Rules, and why

- **One engine per scene, one element per moving node, one run per movement the app decides on.** The engine hands
  motion over between runs on the same element, so a new run starts from where the old one is and as fast as it is
  going. Two engines, or two elements on one node, fight over it and the hand-over is lost.
- **Never set `Transform`, `Opacity`, `FractionalTranslation` or an implicit animation yourself on a widget gerak
  moves.** `Moved` owns its transform and opacity and writes them every frame, so your own is a second owner: it
  fights, lags a frame or flickers, and the scene check reports it as "drawn differs". Drive every other property as
  a pose key too (a colour mix, a blur, a clip), so `keyframes`, `scrub` and smoothing reach it and the checks see it.
  Show it with `Painted(node:, paint:)`, or with `Posed(node:, pick:, builder:)` where a widget has to be built from it:
  both do nothing while the node only moves. `Moved(builder:)` builds on every pose, so keep it for a small widget whose
  look changes as often.
- **A move is a pure function of its own time.** No `DateTime.now()`, `Stopwatch`, `Random()` or frame counting
  inside one: the same calls must draw the same frames at 60 and 30 fps, and `check` reports a move that does not.
  Use `seeded(seed)` for scatter and the run's own time `t` for anything that runs with time.
- **A side effect that is not a pose** (repainting a canvas, playing a sound, telling the state machine an animation
  ended) goes in `engine.watch` or `engine.cross`, never in an invisible element or an `addPostFrameCallback`.
  `engine.time()` is the clock as a signal.
- **A fade that plays often avoids `OpacityLayer`.** `Moved` fades through an `Opacity`, which draws the child
  offscreen first on every frame it is between 0 and 1. Use `Scrim(node:, color:, onTap:)` for a dimming backdrop (zero
  rebuilds, isolated boundary), `PageVeil` for a page on a flat colour, `Moved(node: n, selfFade: true, child:
  AsPicture(node: n, child: ...))` (or `selfFade: true` on `GerakPresence`/`SliverGerakPresence` + `AsPicture`) for
  text, cards, or scaling graphics, `Moved(fadeScope: true)` with `fadeColour` and `fadeTextStyle` for a few short
  labels, and `CanvasWriter(selfFade: true)` on a canvas.
- **Isolate moving nodes inside sheets, viewports, and stacked routes.** Pass `repaintBoundary: true` on `Moved` so
  transform updates dirty neither the enclosing shadow/route/viewport boundary nor the child, while keeping outside-bounds
  hit-testing intact.
- **Many alike things are one element.** Snow, stars or a field of dots that follow one rule are one element whose move
  gives the time, with the painter placing each from it. Keep an element each only for things that react on their own.
- **Motion nobody sees pauses on a pausable time.** Run ambient loops with `time: engine.pausableTime()` and
  `pause()` it while they are hidden: they hold, let the engine sleep, and go on from there on `resume()`. Stopping
  and restarting a loop, or fading its lane, jumps. `setRate(0.25, ms: 200)` on that time is slow motion.
- **A rewind is the engine's.** `createEngine(history: ms)`, then `engine.rewindTo(time)` each frame and `resume()`.
  Never record poses to play them back: they can't be gone on from.
- **Quick taps need two calls.** What comes back while it leaves takes its exit back with `element.stay()`, then a run:
  `if (card.stay()) card.springTo(shown)`, and a new element only when it returns false. What may have been told to move
  later (`at:`, a stagger) drops that first: `card..stop(waiting: true)..springTo(next)`. Without them the run does
  nothing, or an old one starts after it.
- **Input is a value.** A scroll offset, a drag or a slider is `engine.value(0)` set from the listener
  (`scrollController.addListener(() => offset.set(controller.offset))`). Smooth one source once with
  `engine.smooth` and share the signal; every run reading it then agrees.
- **Add a drag to the raw value,** never to the smoothed one: `turn.set(turn.current + delta)` with `turn` the
  `engine.value`, not what `engine.smooth` made of it. The smoothed one is still on its way, so each move of the finger
  would lose the rest of that way.
- **A pose that is a function of time** is `element.run(onValue, (t) => ...)` with no `time:`: `t` is then the ms since it
  began. No move of your own is needed for it.
- **State changes go through the app, motion follows.** The app's state (a list, a selection, a mode) is the truth;
  the motion turns each change into runs. Never read a pose back to decide app state.
- **Look before you write.** Reaching for a spring solver, a lerp table, an `AnimationController`, a `Tween`, a
  `TickerProvider` or a depth sort means the export probably exists: `dart run gerak:docs` and the table first.

## What to read

| The task has | Read |
| --- | --- |
| Items in a `ListView` that animate in, out or with the scroll; a cover flow; a carousel | [references/lists.md](references/lists.md) |
| Cards or layers that turn in 3D: a helix, a flip, a depth stack | [references/depth.md](references/depth.md) |
| 3D models with flutter_scene: glTF, lights, a skinned limb, a tap on a 3D floor | [references/3d.md](references/3d.md) |
| Anything that follows the scroll: progress, a pinned scene, parallax, sections that reveal | [references/scroll.md](references/scroll.md) |
| A page that opens, closes or is swiped back; motion that follows a route's animation | [references/routes.md](references/routes.md) |
| Motion that stutters or drops frames on a phone | the `gerak-smooth` skill, before changing any code |
| A whole app or a new screen: its layers, pages, buttons, 3D under pages, tests and test builds | the `gerak-app` skill |
| A screen with several states where things move between places (`GerakTheater`, `Prop`, `Shared`) | the `gerak-states` skill |
| Many moving things, or motion that must stay cheap from the start | the guide's "Keeping it smooth" section |
| Many small things on one canvas: particles, crumbs, confetti | [references/particles.md](references/particles.md) |
| A scene to play, loop, pause, seek or scrub, or a video reel | [references/timeline-reel.md](references/timeline-reel.md) |
| Items that move to new places when the layout changes: a reorder, a shuffle, a filter, a grid that reflows | [references/lists.md](references/lists.md), Layout moves |
| Something that follows several values at once, such as a 3D camera or a painter | `dart run gerak:docs Engine.watchAny`, and `SignalListenable` for a `Listenable` |
| A tap or press reaction on top of other motion | a lane per kind of motion, so a reaction adds to what runs below it: `dart run gerak:docs Element.lane`, then `springTo` or `kick` |
| Letters or words that enter one by one | `splitText` and `SplitText`, then `stagger` over `split.nodes` |
| A 2D joint chain whose end is a node | `rig` from `package:gerak/rig.dart`; `dart run gerak:docs rig` |
| Checking motion or reading a check report | the `gerak-check` skill |
| One export, by name | `dart run gerak:docs <name>` |

The full guide is `doc/guide.md` in `package:gerak`, with a section per feature. The example apps under
`packages/gerak_flutter/example`, `packages/gerak_scene/example` and the repo's top-level `examples/shop` show
features wired into a real app with a state machine, a `ChangeNotifier` and provider; each package's tests show the
rest.
