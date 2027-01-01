---
name: gerak-check
description: Which gerak check to run in Dart and Flutter, and how to read its report. Use it whenever motion built with gerak needs checking or a check has reported something - writing a script for `dart run gerak:check`, a scene check or a reel render, a report that is not clean, jumps, settledOff, frameRate, "drawn differs", "held over text", nothing followed, a reel's frames - and before calling any motion work done.
---

# Checking gerak motion in Dart and Flutter

Each check plays the motion on virtual time (a manual clock, or flutter_test's fake clock) and reads what gerak
wrote, so its answer does not depend on how fast the machine is. Each one is enough on its own: write no other
golden test, frame probe or screenshot loop. For the same reason a clean report doesn't say the motion runs smoothly on
a phone: for stutter, use the `gerak-smooth` skill.

## Which check, when

| Moment | Run |
| --- | --- |
| After every change to the motion file | `dart run gerak:check motion.dart script.json --name <function>` (pure Dart, about a second) |
| Once the motion is clean, to see the app's looks and wiring | `checkScene(tester, () => const MyApp(), script, sheet: 'build/sheet.png')` in a `flutter test`, with `frame` steps |
| After making something paint or build less | the same scene check with `checkRepaints: true`, which finds what still shows something old |
| A layout that must work on a phone too | the same scene check with `size: const Size(390, 844)` as well |
| A reel or video | `renderReel(tester, () => const MyReel(), ms: ..., out: 'build/reel', verify: true, sheet: ..., mp4: 'build/reel.mp4')` |
| A video of an app being used | the same with `script:` (a `SceneScript`) in place of `ms:`, so its taps and drags play at their frames |
| Whether a change of the code changed anything that is seen | `renderReel(..., against: 'test/goldens/reel')`, and look at its `diffSheet`; approve with `flutter test --update-goldens`, on the same machine |
| Pictures of an app that runs, step by step | give its stage a `HeldClock`, and call `forward(ms)` before each picture |

`dart run gerak_flutter:check` is the same command for an app that depends only on gerak_flutter. The motion file
must not import Flutter; the command says so if it does. `checkScene` and `renderReel` come from
`package:gerak_flutter/testing.dart`, run inside `testWidgets`, need no clock of the app's own (every `FrameClock`
reads the test's frame time while they run), and unmount the app when done.

## Writing the motion script (JSON)

- `{"bursts": [[step, step], [step]], "settle": 3000, "limits": {...}}`. A step is `{"call": "add", "args": [300]}`,
  `{"sweep": "scroll", "from": 0, "to": 1200, "ms": 800}` for a drag or a scroll, or `{"probe": "after add"}` to record
  poses and each element's runs. `"after": 120` on a step waits that many ms before it.
- Play what a user does, in bursts, with the gaps a user leaves: the check compares a pass that waits for rest before
  each step with one that overlaps them, which is how a motion that ends somewhere different when hurried is found.
- A timed reel's script is one `call` and a `settle` past the film's length, with no `probe` steps.

## Writing the scene script (JSON)

- Steps: `{"tap": {"key": "add"}}` (a `ValueKey<String>`), `{"tap": {"text": "Add"}}`, `{"tap": {"tooltip": "Add"}}`,
  `{"drag": {"key": "helix"}, "by": [0, -300], "ms": 300}`, `{"type": {"key": "name"}, "text": "Back day"}` (taps the
  field, or the one inside the target, and types a letter at a time), `{"hold": {"text": "Squat"}, "ms": 700, "by":
  [0, 120], "moveMs": 300}` (a long press, then a move while held), `{"wait": 500}`, `{"calm": true}` (reduced motion from
  here on, as when the phone's setting changes with the app open), and `{"frame": "after add"}` for
  each state worth seeing on the sheet. Parse with `SceneScript.parse(json)`. A `drag` of `[0, 0]` is not a press:
  it still sends a move, which a long-press handler reads as a real move. Use `hold`.
- Nodes are named by their `GerakNode.name`, numbered `name#2` and on when a name repeats. Give nodes names.

## Reading the report

Read in this order, and stop as soon as one says the check did not run as meant.

1. **`errors`.** An input that throws, a finder that matches nothing, an exception from the app, or a script error.
2. **`followed`** (scene check). 0 nodes means nothing was checked, however clean the rest looks. `moved` 0 means the
   app never ran the motion: fix the wiring, not the motion.
3. **`jumps`.** A node moved too far in one frame, or (scene check) was "drawn somewhere else for one frame": it
   showed at a new place for a single frame and came back. The finding names the node and the time; open that
   moment in the motion. A jump is usually a run that starts from a place the node is not at. A one-frame blink is
   usually a layout change (an item removed, a slot moved) drawn a frame before the offset that hides it: start the
   offset's run while that frame builds (in `build` or `didUpdateWidget`), which gerak draws in the same frame, not
   from a post-frame callback. `bar number fill jumps` (scene check) is a number that a painter or a builder shows, as
   `fill` of the node `bar`. One that may jump, such as a count that goes up by one, goes in `allowNumberJumps`
   (`'bar.digit'`, or `'bar'` for all its numbers); a `set` or a `jumpTo` needs no entry.
4. **`settledOff`** (motion check). Hurried input ends somewhere else than patient input. The final pose must follow
   from the inputs alone, never from the order or timing of the calls.
5. **`frameRate`** (motion check). A pose differs between 60 and 30 fps: `DateTime.now()`, `Random()` or frame counting
   inside a move.
6. **`findings`** (scene check). "Drawn differs" means a second owner changes a transform or opacity inside a `Moved`;
   the finding names the widget and what built it (`FadeTransition in AnimatedOpacity`, a `Transform in
   StretchingOverscrollIndicator`, a field's error line). Let the pose carry it, or give that widget a still node of
   its own; for `AnimatedOpacity`, `AnimatedSlide` and their kin, use `Eased` in their place. "Held over text" means
   a moving node came to rest over text that can be seen; text hidden, offstage, clipped or scrolled away, or under a
   solid surface painted over it, is not counted. Move the path or the text, or pass the node's name in
   `allowOverlap` when the overlap is meant (`'name *'` covers a node and every node named after it, such as a split text's letters). "Drawn unmoved" is a `Moved` drawn as it is until the engine first wrote its
   node, whose first pose then faded or moved it in one frame: make its element at once, or give the node a starting
   pose with `GerakNode(rest: ...)`. "Dropped keys" is a move that stopped returning a key it returned before, usually when
   it became calm: return the same keys every time. "Old picture" (with `checkRepaints`) is a part of the page that looks
   different once all of it is built and painted anew: what is drawn there was never told of a change. Give its painter a
   `repaint:`, or use `Painted`, which hears of its own numbers. With `checkCost`, "same build" is a widget
   that is built again frame after frame while what it shows stays the same: use `Posed`, or listen to less. "Hidden
   paint" is a large repaint boundary that is painted again and again while nothing of it can be seen: leave it out with
   `Offstage` while something covers it, or stop what moves in it.
   A finding names the named node it is drawn inside, as `roll in#19 (in track 3)`; name a `RollingCount` with `name:`.
8. **`stillMoving`** (scene check). Nodes still moving when `settle` ran out. A node that loops on purpose for as long
   as the screen shows, such as a creature breathing, goes in `idle`: the wait stops waiting for it and the report
   leaves it out, while its other findings still count.
9. **`warnings`** (scene check). "No element" is a `Moved` whose node the engine never wrote: give it an element, even
   one that only holds still. "Never shown" is one kept offstage the whole check, which finders skip. Neither makes
   the report unclean.

Pass `padding: EdgeInsets.only(top: 47, bottom: 34)` (or the phone's own) to `checkScene` and `renderReel` so a layout
that reads `MediaQuery.padding` is checked with a notch and home bar.

For motion that starts late or not at all, a `probe` at that moment shows each element's runs and their state.

## Pose-key hygiene (avoiding silent typos)

- Prefer the typed `pose(...)` builder (e.g. `pose(x: 120, opacity: 1)`) and `PoseKey.*` constants (e.g. `PoseKey.x`,
  `pose.valueOf(PoseKey.opacity)`) over raw string literals like `'opactiy'` or `'sacel'`, which gerak otherwise treats
  as custom keys and silently ignores on standard renderers.
- For code that still constructs raw `Pose` maps (or mixes standard keys with custom painter keys), opt in to typo
  detection with `unknownPoseKeys(values, allowed: {...})`, `debugOnUnknownPoseKey`, or
  `checkedPose(values, allowed: {'melt'})`. The check runs only inside `assert` when opted in, so custom painters never
  hit false positives.

## When to stop

- **`clean` is not a reason to ship: look at the sheet.** The rules find broken motion, not wrong motion. Open the
  sheet PNG and compare it with what was asked for.
- **`clean` says nothing of numbers that aren't on a node.** The scene check follows where nodes are, how large and how faint,
  and every number on them. What a painter takes from elsewhere, such as an `engine.smooth` it reads itself, can jump and
  the report stays clean: put it on a node, or look at the sheet.
- **`stillMoving` never decides `clean`.** Read it when the sheet looks wrong; do not chase it otherwise.
- **Once the motion check is clean and the sheet looks right, the motion is done.** Each further run costs time and
  finds nothing new; run again only after a change.
