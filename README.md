# gerak for Dart and Flutter

A port of [gerak](https://github.com/chahyasantoso/gerak): the app adds, changes and removes
movements on its elements, and gerak keeps the motion continuous, combined, timed and repeatable.

The full reference is [`packages/gerak/doc/guide.md`](packages/gerak/doc/guide.md), and
`dart run gerak:docs <name>` prints the doc comment of any export.

To see what gerak_flutter gives you over plain Flutter, and what it costs, read
[`packages/gerak_flutter/doc/why-gerak.md`](packages/gerak_flutter/doc/why-gerak.md).

## Packages

- `packages/gerak`: the pure Dart core (engine, lanes, values, smooth, watch, cross, derive, and the
  timeline) and the
  moves (springTo, kick, shift, easeTo, arc, throwOut, keyframes, follow, oscillate, loop, scrub,
  stepped, stagger, and `along` on a `path`), the joint chain in `package:gerak/rig.dart`, and record, replay and the motion
  check in `package:gerak/tools.dart`. No Flutter import.
- `packages/gerak_flutter`: a frame clock, a widget writer (`GerakNode` and `Moved`), a canvas
  writer (`CanvasWriter` and `GerakCanvas`), `composeWriters` / `routeWriters`, `splitText` with
  its `SplitText` widget, the `Scrubber` widget for timelines, `scrollValue` for scroll-driven
  motion, `place` and `relayout` for layout moves, and `DepthStack` with `Perspective`
  for 3D scenes, and the scene check and reel render in `package:gerak_flutter/testing.dart`.
  It exports the
  core too, with `Element` as `GerakElement` so Flutter's own `Element` keeps its name.
- `packages/gerak_flutter/example`: the cookie jar demo, with cookies as widgets, crumbs on a canvas
  and a split title.
- `packages/gerak_flutter/examples/helix`: a list builder on a 3D helix that you drag, fling, scroll
  or tap, and a tour of one full turn with a scrubber.
- `packages/gerak_flutter/examples/lists`: gerak with Flutter lists, three ways in one app: items
  that spring in, are thrown out and glide to new places on a shuffle in a `ListView`, a cover flow posed by a `ListView`'s scroll, and
  the helix turned by a real scroll view with snapping.
- `packages/gerak_flutter/examples/stickman_scroll`: a scroll story, ported from the web: a stickman
  walks, crouches, leaps through a portal and lands as you scroll, with chapters that come in as they
  scroll into view, all driven by `scrollValue`.
- `packages/gerak_flutter/examples/stickman_scene`: the stickman scene, ported from the web, on a
  looping `Timeline` with a `Scrubber`: he walks in, leaps through a portal that wipes to a sunset,
  lands in a puff of dust and waves while a comet traces a ribbon, then a curtain joins the loop.
- `packages/gerak_flutter/examples/bang_motion`: the looping title bumper, ported from the web, on a
  `Timeline` with a `Scrubber` to pause it and drag through it.
- `packages/gerak_flutter/examples/landscape`: the sunset landscape, ported from the web: a pelican
  cycles along the shore in a 12 second loop that joins seamlessly, the hills shift with the pointer,
  a tap sends a gust through the bamboo, birds, lanterns and bike, and dragging over the lake leaves rings.
- `packages/gerak_flutter/examples/reel`: the short title piece from the web reel, on a `Timeline`
  with a `Scrubber`, and `tool/render_reel_test.dart`, which renders it to PNG frames, a contact
  sheet and an MP4 and checks a second render matches.
- `packages/gerak_flutter/examples/shop`: Toy Box, a Christmas toy shop for portrait phones, with
  widgets, canvases and a 3D shelf moved by one engine: screen transitions, a gerak-own hero into the
  product page, a gift sack, a three-step checkout and an order page with a sleigh. Its tests walk a
  whole shopping trip on three phone sizes and render that trip as a reel.
- `packages/gerak_scene`: `SceneWriter`, which moves [flutter_scene](https://pub.dev/packages/flutter_scene)
  nodes from gerak poses, so the same moves drive real 3D models.
- `packages/gerak_scene/example`: six lit blocks that fall in, spin on a turntable and move between a
  ring, a tower and a wave, with one lifted and spun.
- `packages/gerak_scene/examples/arm`: a skinned glTF arm whose joints follow a gerak rig, reaching
  for a ball with two-bone IK while you move the ball or let it wander.

## Split text

`splitText('Cookie jar')` cuts text into letters (grapheme clusters, so emoji and accents stay
whole) or words (`by: SplitTextBy.words`), each with its own `GerakNode`. `SplitText(split)` lays the
whole text out once, as a `Text` would, then draws each piece as a `Moved` at the box that layout
gave it, so kerning and line breaks are those of the full text. Screen readers get the whole text as
one label. Give `split.nodes` to `engine.element` and offset their runs with `stagger`, and call
`split.dispose()` when done.

## Run

```sh
cd packages/gerak && dart pub get && dart test
cd ../gerak_flutter && flutter pub get && flutter test
cd example && flutter run -d windows   # or chrome, or an Android device
cd ../examples/helix && flutter run -d windows
cd ../lists && flutter run -d windows
cd ../stickman_scroll && flutter run -d windows
cd ../stickman_scene && flutter run -d windows
cd ../bang_motion && flutter run -d windows
cd ../landscape && flutter run -d windows
cd ../reel && flutter run -d windows   # flutter test tool/render_reel_test.dart renders it
cd ../shop && flutter run --enable-flutter-gpu   # a portrait phone or emulator
cd ../../../gerak_scene && flutter pub get && flutter test --enable-impeller --enable-flutter-gpu
cd example && flutter run -d windows --enable-flutter-gpu
cd ../examples/arm && flutter run -d windows --enable-flutter-gpu
```

## 3D

The widget writer reads `x`, `y`, `depth`, `perspective`, `rotate`, `rotateX`, `rotateY` and the
scales, so a `Moved` can sit and turn in 3D. Put the moved widgets in a `DepthStack` so they paint far
to near by their `depth` each frame (a plain `Stack` paints in list order), and wrap it in one
`Perspective(distance: 800)` so they share a vanishing point.

## Real 3D with flutter_scene

`SceneWriter` writes poses to flutter_scene `Node`s. The first write keeps each node's rest place,
turn and scale, and the pose adds to them: `x`, `y` and `z` move it, `rotate`, `rotateX` and
`rotateY` turn it in degrees (in that order, as in the three.js writer), and `scale`, `scaleX`,
`scaleY` and `scaleZ` multiply its size. `opacity` fades the node's own materials and hides it at 0.
Keys of your own go in `custom`.

`rigSkeleton` lays a gerak `rig` onto a skinned glTF model's joint nodes, so the rig's chain and
its two-bone IK bend a real skin; see `packages/gerak_scene/README.md`.

```dart
final writer = SceneWriter();
final engine = createEngine<Node>(clock: FrameClock(), writer: writer);
final cube = engine.element(node);
cube.run(springTo, {'to': {'y': 1.0, 'rotateY': 90.0}});
```

flutter_scene draws with Flutter GPU, so it needs Flutter 3.47 or newer and the GPU switched on:
`flutter run --enable-flutter-gpu`, or once in the app's runner (the example's Windows, Linux,
macOS and Android runners already do this). It is pinned to 0.24.6 because it is still before 1.0.
Tests that draw need `flutter test --enable-impeller --enable-flutter-gpu`; without it they skip.

## 3D math

`project3d(point, lens, stage)` turns a point in a 3D scene into a point on screen (with its depth
and whether it is in view), and `unproject3d` turns a screen point and a depth back into the scene.
`viewSize3d` gives the width and height the view covers at a depth, so a flat layer can be sized to
fill it. `matrixFromEuler3d` and `euler3dFromMatrix` convert gerak's `rotate`, `rotateX` and
`rotateY` (order ZXY, in degrees) to and from a rotation matrix. All of it is pure Dart in
`package:gerak/moves.dart`, so motion modules can use it without Flutter.

With flutter_scene, `lensOf(camera)` reads a camera as a `Lens3d` that matches what it draws, and
`pointOnPlane(camera, tap, viewSize, origin:, normal:)` finds where a tap lands on a floor, a wall
or an object's own plane:

```dart
final hit = pointOnPlane(camera, details.localPosition, size,
    origin: plane.position, normal: vm.Vector3(0, 0, 1));
```

The arm example uses it: tap anywhere and the ball goes there, brought into the arm's reach.

## Scroll values

```dart
final scroll = scrollValue(engine, controller, section: chapterKey, span: ScrollSpan.pin);
element.run(scrub(easeTo, ms: 1), const EaseToParams(to: {'x': 200}, ms: 1),
    time: scroll.value);
scroll.cross(0.5, (direction) => direction == Direction.forward ? openPanel() : closePanel());
// Wrap the scroll view so the value is read when it lays out or resizes:
ScrollValueRefresh(scroll: [scroll], child: ListView(controller: controller, children: ...));
```

`scrollValue` sets a value from 0 to 1 from a `ScrollController`, on the scroll view's own axis,
only when the number changes. Without `section` it is the whole scroll range. With `section`, a
`GlobalKey` on a widget inside the scroll view, `ScrollSpan.pass` (default) runs from the
section's start entering the view to its end leaving it, and `ScrollSpan.pin` from its start
meeting the view's start to its end meeting the view's end. `cross` fires once per direction at
a threshold, never at creation, and `stop` lets go of the controller. `scrollShare` is the same
math on plain numbers, and `reducedMotion(context)` reads the platform's setting to turn
animations off. The lists example's cover flow fills a progress bar from a scroll value.

## Layout moves

```dart
// Measure, change the layout, and let every listed element glide from its old place to its new one.
relayout([for (final tile in tiles) tile.element], () => setState(() => items.shuffle()));
final centre = place(node); // the node's layout centre in the view, without its own pose
final inCard = place(node, origin: cardNode); // the same, from the top left of another node's box
final seen = place(node, drawn: true); // where it is drawn now, its own pose counted
```

`relayout` measures each element's `Moved` box, runs the change, and after the next layout runs
`shift` by the old place less the new one on an add lane (`'layout'` by default), so each element is
drawn where it was in the very frame the layout changed and springs into its new place. A second
`relayout` mid-glide adds to what is left, so the speed stays continuous. When an element and one of
its ancestors are both listed, the child moves only by its change inside the ancestor. Elements not
laid out before or after the change are skipped. The change can also be empty when the rebuild is
already on its way, as in the lists example, where the controller tells its listeners right after
the motion plays the effect. `place` reads where a `Moved` was laid out, before its pose: the
Flutter take on gerak's `place(node, origin)`. Tap the shuffle button on the lists example's
Animated tab to see it.

## Timeline and scrubber

```dart
final timeline = createTimeline<Object>(
  clock: FrameClock(),
  writer: WidgetWriter(),
  ms: 3000,
  loop: true,
  build: (engine) {
    engine.element(card, const {'x': 0}).run(springTo, SpringToParams(to: {'x': 180}));
  },
);
// Somewhere in the tree, for example at the bottom of a Stack:
Scrubber(timeline: timeline)
```

`build` runs on a fresh engine at scene time 0, so every time shows the same poses however it was
reached: playing at any frame rate, seeking forward or back, or looping. `poses()` and `cuts()` give
the current build's last poses; pass `label:` to name nodes there. `Scrubber` has a play and pause
button, a track to drag or tap (which pauses and seeks) and the time in ms. It is drawn by hand with
no Material, reads as a slider to screen readers, and stops listening when it is removed. Call
`timeline.dispose()` when done.

## Rig

`rig(engine, driver, spec, nodeOf)` builds a 2D joint chain of derived elements. A root joint starts
at the driver's x and y; each child starts at its parent's end. A joint's angle is its parent's (or
the driver's `rotate`), plus its `rest`, plus the driver's key named after the joint, so moving the
driver's `shoulder` key bends the shoulder. Add `ik: TwoBoneIk(...)` to solve two chained joints
toward `IkTarget.point(x, y)` or `IkTarget.element(e)` each frame, bending `Bend.cw` or `Bend.ccw`.

```dart
final joints = rig(engine, driver, RigSpec(joints: const [
  Joint(name: 'shoulder', length: 40, rest: 0),
  Joint(name: 'elbow', parent: 'shoulder', length: 30, rest: 20),
]), (name) => GerakNode(name: name));
```

## Motion check

`checkMotion(motion, script)` runs a motion on a manual clock three times and reports what would
look wrong on screen: jumps, elements that settle somewhere else when inputs overlap, and poses that
differ at 30 fps from 60 fps. A motion is a generic function, so the same code runs in the app and
in the check:

```dart
MotionInputs arm<N>(MotionScene<N> scene) {
  final box = scene.engine.element(scene.node('box'), {'x': 0.0});
  return {'go': () => box.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 300))};
}

final report = checkMotion(arm, parseMotionScript('{"bursts": [[{"call": "go"}]]}'));
print(report); // "clean", or each finding
```

The script is the same JSON as gerak's: bursts of `call`, `sweep` and `probe` steps with `after`,
`settle`, and `limits`. In the app, `motionScene(engine, (name, props) => ...)` hands a motion real
nodes. Keep a motion's state inside the function, since each pass calls it afresh, and read the time
with `engine.time().current`, never `DateTime.now()`, a frame count or a random number.

## Agent tools

Commands for agents (and people), from a project that depends on gerak (or `gerak_flutter:` in
place of `gerak:` for an app that depends only on gerak_flutter):

```sh
dart run gerak:skills                      # install the gerak and gerak-check skills into .claude/skills
dart run gerak:skills --check              # list installed skill files that are missing, differ or extra
dart run gerak:docs springTo               # an export's signature and doc comment; Element.run for a member
dart run gerak:docs                        # every documented name, by file
dart run gerak:check motion.dart script.json --name jar   # the motion check as JSON; --text for a summary
```

In a `flutter test`, `package:gerak_flutter/testing.dart` checks the real app:

```dart
testWidgets('delete draws nothing out of place', (tester) async {
  final report = await checkScene(
    tester,
    () => const ListsApp(),
    SceneScript.parse('{"steps": [{"tap": {"tooltip": "Delete"}}, {"wait": 1500}, {"frame": "after"}]}'),
    sheet: 'build/sheet.png',
  );
  expect(report.clean, isTrue, reason: '$report');
});

testWidgets('the tour renders the same twice', (tester) async {
  final reel = await renderReel(tester, () => const Tour(), ms: 4000, out: 'build/tour',
      verify: true, sheet: 'build/tour.png', mp4: 'build/tour.mp4');
  expect(reel.clean, isTrue, reason: '$reel');
});
```

`checkScene` pumps the app a frame at a time on the test's fake clock through taps, drags, waits
and `frame` steps, follows every `Moved` as it is drawn (layout and transform together), and
reports jumps, a node drawn somewhere else for a single frame, a transform or opacity inside a
`Moved` changed by something other than its pose ("drawn differs"), and a node that came to rest
over text ("held over text"), with a contact sheet of the `frame` steps. `renderReel` writes each
frame as a PNG, joins them into an MP4 with ffmpeg, and with `verify` renders again from a fresh
app and lists the frames that differ. Both make every `FrameClock` read the test's frame time, so
the app needs no clock of its own. The lists example's scene check guards the delete flicker: with
that fix undone it reports each item below as drawn somewhere else for one frame.

`check` exits 0 when clean, 1 with findings and 2 when it could not run. The motion file must import
only pure Dart packages (`package:gerak/...`), never Flutter, which is what lets it run on numbers in
about a second. The skills ship in `packages/gerak/skills`.

## A Dart note

`element.run(move, params)` infers its params type from both arguments, so write `1000.0` rather
than `1000`, and `<String, double>{'x': 60}` for a pose literal passed as params.

## Not ported yet

The page tools (including the global timeline registry they read). They play a web page in a
browser; in Flutter, `checkScene` and `renderReel` do that job.
The browser-only checks (a module reading `document`,
or asking its scene for more than engine and node) have no Dart counterpart, since the types rule
them out.
