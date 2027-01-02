# Plan: what to fix and build next

Written on 1 January 2027, against `main` at `0c7b632`, and approved as a whole the same day. It folds together the open ends of
this repository and what came up while building apps on gerak. Ideas that are further off are in [next-ideas.md](next-ideas.md).
What turned out differently on the way is under [Changes on the way](#changes-on-the-way).

"Measured" means it was tried on that commit. "Trial" means a fix was written in a throwaway copy to see whether it works. The
rest is read from the code.

| Step | What you get | Size | Pull requests |
| --- | --- | --- | --- |
| [1. Quick taps](#1-quick-taps) | Four engine bugs gone that show when somebody taps quickly | Small | 1 |
| [2. Upkeep](#2-upkeep) | Every test runs on every pull request, one code style, no leftovers | Small | 1 |
| [3. Small fixes](#3-small-fixes) | Fewer traps, and skills that name the ones that stay | Medium | 1 |
| [4. Redraw only what changed](#4-redraw-only-what-changed) | Less work per frame, and painted numbers that are checked | Medium | 1 |
| [5. GerakTheater](#5-geraktheater) | One table that says where everything is in each state | Large | 2 |
| [6. Measuring and comparing](#6-measuring-and-comparing) | A table of slow moments from one command, and pictures compared with approved ones | Large | 3 |
| [7. Lighter drawing](#7-lighter-drawing) | Cheap rims and shadows, two new cost findings, cheaper 3D | Medium to large | 3 |

The order matters in two places. Step 5 gets simpler with 1 and 4, and step 7 can only be judged with 6. Each pull request stands
by itself, so the work can stop after any of them.

## 1. Quick taps

All four were measured, and all four worked in the trial. With the trial in place the 682 tests of `gerak` and the 445 of
`gerak_flutter` still passed.

| What happens | Today | In the trial |
| --- | --- | --- |
| A smoothed value is put back to 0 and sent to 1 in the same tick | Stays at 1, nothing moves | Goes from 0 to 1 |
| A spring starts in the same tick as `set` | Swings from −33.42 to 1.52 | 0.00 to 1.02 |
| Something else is asked for while a delayed run waits | The old run still comes: asked for 40, rests at 100 | Rests at 40 |
| A leaving element is called back | Ignored without a word, and it goes | Turns round from where it is, at the speed it has |

### Changes

- **`core/value.dart`:** a smoothed value sets off from a jump made in the same tick, in place of dropping it. One small function,
  used by a plain `set` and by a fling.
- **`core/element.dart`:** a run that only puts something somewhere knows the speed it leaves with: 0 for `set`, the speed it had
  for `stay`. A run that starts in the same tick takes that speed and no longer works one out across the jump. One rule for both.
- **`stop(waiting: true)`:** calls off what has not begun yet and leaves alone what moves. `stop()` can do it today, but it also
  stops the other keys halfway: in the same test `y` stayed at 18 of 50.
- **`element.stay()`:** calls an exit off. The element rests where it is and takes runs again. In debug builds, a run on an element
  that is leaving says so once.
- **`GerakPresence` and `SliverGerakPresence`:** use `stay()` in place of a new element made from the old pose, so what comes back
  keeps its speed and some code goes.

```dart
card
  ..stop(waiting: true)
  ..springTo({'x': 40});

card
  ..stay()
  ..springTo({'x': 0, 'opacity': 1});
```

### Why not by default

A new run could call off the waiting ones by itself. Apps that line runs up ahead of time would lose some of them without a word,
and `examples/motion_art` does line them up, in three of its scenes. So it stays something you ask for.

### To look out for

- **More than one lane.** The trial got this wrong: with a second lane that added 30, `stay()` jumped from 80 to 110. The main lane
  has to get only its own share of the pose. That gets a test of its own.
- **Recording and rewind.** `stay` becomes a call of its own, so `record`, `replay` and an engine with a history know it. `Call` is
  a sealed class: an app that switches over all calls has to add a case. The changelog says so.

**Done when** each row of the table has a test that fails on today's code, `stay` has tests for two lanes, for an exit that has not
begun, for being called back several times and for rewind, and the guide and the `gerak` skill show both calls.

## 2. Upkeep

- **Tests that nobody runs:** the examples in `packages/gerak_flutter/example` (20 tests) and `packages/gerak_scene/example` (13,
  and 7 that need a graphics chip) pass, but `checks.yaml` leaves them out. Add both to the list there.
- **Code style:** 29 files are not formatted, and nothing checks it. Format them in a commit of its own, then let the checks run
  `dart format --set-exit-if-changed`.
- **The shop's 3D tests** have not been run since they were left out of an earlier pull request. Run them once on a computer with a
  graphics chip, and write down the result.
- **Old branches and worktrees:** 37 remote branches and 26 worktrees are left over. Deleting can't be undone, so the exact
  list comes first and waits for a yes of its own.

**Done when** the checks are green with the two examples and the format step in them.

## 3. Small fixes

| What happens | Fix |
| --- | --- |
| A digit that is already rolling rolls on when "Remove animations" is switched on (measured: 272 ms more) | `rolling.dart`: go to the end at once |
| A page that is turned back halfway takes as long as a whole way | `EaseToParams(distance:)`: `ms` is for a way this long, and a shorter one takes less. Left out, all stays as it is |
| A run started by `engine.after` begins up to a frame late (measured: .17 where a run with the same time was at .23), and timers in timers add up (four of 100 ms ended at 416.7) | What a timer starts begins when the timer was due, but never before the last frame that was drawn |
| "Be there, but later" has no move: `easeTo` refuses `ms: 0`, `set` has no `at` | Export `jumpTo`, which `cascade.dart` has for itself today |
| A 3D camera that follows five values needs five watchers, and may hear five times in one frame | `engine.watchAny(signals, fn)`, once a frame, and the same as a `Listenable` in `gerak_flutter` |

And lines for the skills, where the code is right but easy to get wrong:

- **`gerak`:** the two calls of step 1, `onValue` without a value as a function of time, and adding a drag to the raw value and not
  to the smoothed one.
- **`gerak-check`:** what the check can't see, until step 4.
- **`gerak-app`:** state tells of what changed and never that time went by; an `==` that begins with `identical`; strict inference
  switched on, as a widget without its types may only fail on a phone; what a web prototype needs for a mouse and a wheel.

**Done when** each row has a test, and the guide's own examples still run.

## 4. Redraw only what changed

Measured with a box that moves and holds a painted glass, over 24 frames in which only its place changed:

| | Today | With `repaintBoundary: true` |
| --- | --- | --- |
| The page round it was painted | 21 times | 0 times |
| The glass in it was painted and built | 21 times | 24 times |

The boundary helps the page, but the glass is still made again for every step although it looks the same.

- **`GerakNode.numbers`:** a `ValueListenable` with only the keys that are not a place, a turn, a scale or the opacity. It tells
  nobody when something just moves.
- **`Painted(node:)`** draws with those numbers and builds nothing. **`Posed<T>(node:, pick:)`** builds only when what it picks has
  changed.
- **`node.read(key)`** gives the resting value for a key that isn't there, and `transformKeys` is exported.
- **`checkScene` follows painted numbers too.** Measured: the same faulty move was caught on a box (200 px) and missed on a painted
  bar, where the report said "clean". A number has no pixels, so its jumps are judged by the range it covers; what is set on
  purpose doesn't count.
- **A check that nothing old stays on the page:** compare the page with the same page built anew. Whoever repaints less can forget
  something, and this is what finds it.

Left out on purpose: a painter that notices by itself which numbers it reads. It needs a global "who is painting now", and a node's
own numbers give nearly the same without one.

**Done when** the table above reads 0 in every cell of a test that uses the new widgets, and the faulty bar is found.

## 5. GerakTheater

`GerakPresence` and `GerakSwitcher` know "in" and "out". A screen with six states has thirty ways from one to another, and today an
app writes them by hand and forgets some. A theater turns it round: you write where each thing **is** in each state, and the way
there follows from where it is now.

```dart
GerakTheater<Tea, Never>(
  state: tea, // an enum or a sealed class
  props: [
    Prop(
      'bag',
      at: (tea) => switch (tea) {
        Waiting() || Ready() => null, // not on the stage
        Brewing() => const {'y': 0},
      },
      away: const {'y': -640},
      child: const Bag(),
    ),
  ],
)
```

A first version has been tried in an app, on a whole page with six states. It is rewritten here, not copied: steps 1 and 4 take over
a part of what it had to do by itself.

- **Layers:** the rules are plain Dart in `gerak` (who is where, how it gets there), with no widgets. `gerak_flutter` only shows
  them. The app's state is a value that goes in, so it works with any state management, and the theater never decides anything.
- **Sealed classes** for the ways to go (`Swing`, `Glide`, `Jump`, `Apart`) and the ways to leave (`Back`, `Off`).
- **Imports of its own,** `package:gerak/theater.dart` and `package:gerak_flutter/theater.dart`. Names as short as `Back` and `Jump`
  must not land in every app that uses gerak.
- **`Shared`:** a number with a place in every state but nothing to show, such as how far a page is open.
- **`checkStates`:** goes from every state to every other, interrupted by every third one at four moments, and asks whether all ends
  in its place. It needs no script.

**Pull request 5a:** the plain Dart part with `checkStates` and its tests. **5b:** the widgets, a small demo in the example app, a
part of the guide, and a new skill `gerak-states`.

**Done when** the demo passes `checkStates` and `checkScene`, a prop that only moves paints and builds nothing, and "Remove
animations" works, which the first version never tried.

## 6. Measuring and comparing

- **6a. A row for each moment.** `FrameLog` gets a stretch for each change and another for what stands still after it, a report as
  JSON, and the number of pictures a 3D scene skipped: those are late in no list. The theater can tell it each change by itself.
- **6b. `dart run gerak_flutter:phone`.** It starts the app, taps through it, compares builds in turns and prints one table. What is
  the app's own goes in a small JSON file: its id, the taps, the ways to start it. It stops by itself when another app is in front.
  Written in Dart, so nobody has to install anything else.
- **6c. Pictures to compare with.** `renderReel(against:)` compares with a folder of approved pictures and puts what differs on one
  sheet: before, now, and where. `HeldClock` is a clock that stands still and goes on by a given number of ms, for a running app.

Left for later: filming a real web page from outside. It needs Node and Chrome, and `HeldClock` is the part an app can't do without.

**Done when** one command gives a table for the shop on a real phone, and a one-pixel change in a reel is found.

## 7. Lighter drawing

- **7a. `Rimmed`:** a white rim and a soft shadow round a picture, in one shader that comes with `gerak_flutter`. Drawn as copies it
  takes 18 more pictures. In one app, on a phone, about 60% of the frames came late with the copies and none with a shader.
- **7b. Two findings for `checkCost`:** something large is painted although an opaque thing lies over all of it, and something is
  built again although it looks the same, with the name of what asked for it. The first is the hardest part of this step: if it
  can't be told for certain, it stays out.
- **7c. 3D:** a scene's view that is only as large as what is in it, colours of a skin that change without a new buffer, and two
  lines in the docs about sizes that are rounded up. The colours need calls that `flutter_scene` doesn't offer to other packages,
  so that part may have to wait for them.

Not worth a change now: the engine looks at every resting element on each frame. Measured on a computer, 1,000 of them cost about
0.01 ms.

**Done when** a phone run with 6b shows the gain for each part. Without one it isn't merged.

## Not in this plan

- **A rig for 3D figures:** large, and it waits for a project that needs it. The Playlift character studio is that project: what it
  needs, in what order, and what motion5 already had is in gerak's `plan/deferred-plan.md`, D93 to D97 (now built in gerak's
  `character-plan.md`) and D98 to D103 (3D aim/camera rig, post-FK skeleton IK, clip `rate`/`from`/`crossfade`, `path3d`, browser
  `gerak/three` bundle, and render/framing tools for its AI-directed cinematic stage). The mixing of turns, clips as moves, two-bone
  IK, aiming, and 3D paths are plain maths, so design them once and port them with the same numbers in the tests. Until then
  flutter_scene's own `AnimationClip` plays the body, and a face runs through `custom`.
- **Tuning on the phone, the public release, several devices, motion from a video, physics:** in
  [next-ideas.md](next-ideas.md). The release is best after step 5, when the names have settled.
- **Wrapping angles on a plain value, switching a layout curve at rest:** each was asked for once. Moves can take the short way round
  already (`wrap:`).
- **Pictures that are shown too early** (done later, on 2 January 2027). An app held to 60 on a 120 Hz screen can finish a light
  picture early, and the screen shows it early: one stays for 8 ms and the next for 25. `SteadyFrames` now lets such a picture wait
  for its turn.

## How the work goes

- One branch and one pull request for each part, and nothing is merged without a yes.
- First a test that fails, then the fix. Every pull request updates the changelogs, and the guide and the skills where they say
  something that is no longer true.
- A phone is only used after asking.

## Changes on the way

- **Step 1:** no run has to know the speed it leaves with. The engine sees by itself which properties a run has just made jump, and
  takes their speed from the ms after in place of the ms before. That covers every move that jumps, not only `set`, and works the
  same in a recording.
- **Step 3:** timers run first in a frame, one after another by when they were due, and nothing a timer starts begins before the last
  frame or call. A move can say that it jumps on purpose, `Move(cuts:)`, because `checkMotion` took a `jumpTo` for a fault.
- **Step 4:** `Painted` has no layer of its own. `Moved(repaintBoundary: true)` gives it one, and the table reads 0 that way. The
  page built anew is not compared pixel by pixel: a picture that is drawn again lies a fraction of a pixel further, which in the
  shop was taken for a fault over a hundred times. Nothing is left there now. The check found a fault of our own too: a `Snapshot`
  kept an old picture when something behind a `RepaintBoundary` inside it was painted again.
- **Step 5a:** what `away` leaves out is as in the thing's place, so `{'y': -640}` falls straight down wherever that is. What goes along
  with a movement is a named cue and no callback, so a way stays plain data. `checkStates` also goes through reduced motion, and tells
  an error that the table throws on a change nobody thought of.
- **Step 6a:** the 3D view already counts the pictures it skips, `Scene.pacedFrameCount`. So `FrameLog` takes any count an app has,
  `counters:`, and knows nothing of 3D.
- **Step 5b:** under reduced motion, what leaves fades where it is and is never seen where it would have gone. `Prop.of` shows a role from a
  file with no widgets in it, so `checkStates` runs in plain Dart. `GerakTheater(frames:)` tells a `FrameLog` each change.
- **Step 6c:** pictures are approved with Flutter's own `--update-goldens`, so there is no new flag to learn. Comparing is exact, with no
  margin: text is drawn a little differently on another system, so approving and comparing belong on the same machine.
- **Step 6b:** the phone has to have Do Not Disturb on, as a message that slides in would be tapped. Three numbers are compared and not
  only the time between frames: on a screen that waits for its own turn, a way that halves the GPU time looks the same without them.
  The runs on a phone found two mistakes that no test had. While the phone is mirrored, Android lists the mirror's screen first, and no
  app is in front there: it now looks at the screen that it touches, and warns of the mirror, which makes frames late. And every Flutter
  app on the phone writes in the same log: it now reads only the lines of the app it measures.
- **Step 7a:** no shader. On the phone the first one took twice as long as the copies it was to replace, as it read the picture 47 times
  for a dot where the copies read it 19 times. A sticker that only moves needs neither: `Rimmed` draws rim and shadow once and keeps
  them with `AsPicture`. Four large ones went from 32% late frames to none. For a picture that changes in every frame a shader with no
  more reads than copies does help, 60 ms to 25 for twelve, and the gerak-smooth skill says how. gerak doesn't ship one, as no app
  needs it that doesn't have its own.
- **Step 7b:** a widget is only told of when nothing it shows changed in the whole run of frames. The last frames of a spring look alike
  too, and there is nothing wrong with those. Something painted with nothing on it counts as hidden as well: in the shop that was the
  sky, painted again in every frame for a shooting star nobody could see.
- **Step 7c:** the camera for a part wraps the whole page's own, so it works for every kind of camera and follows it. The colours of a skin
  have to wait for `flutter_scene`: in 0.25 it has no public call that writes over them. A mesh without a skin can do it already, with
  `MeshGeometry.updateColors`. On the phone the gain only shows when the chip is busy: with four views at once 3% of the frames were late
  with whole pages and none with parts, and with two there was no difference.
