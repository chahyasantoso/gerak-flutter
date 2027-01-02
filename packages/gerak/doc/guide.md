# gerak for Dart and Flutter

gerak moves the things on a Flutter screen, or in a 3D scene or a reel. The app decides when things move; gerak keeps
each motion continuous when it starts, changes or stops, combines motions on one element, and draws the same frames
for the same calls. This page is the complete reference. The agent skills (`dart run gerak:skills`) say which part of
it a task needs, and `dart run gerak:docs <name>` prints the doc comment of any export.

There are three packages:

- **`gerak`** is pure Dart: the engine, the moves, rigs, timelines and the motion check. It never imports Flutter, so a
  motion file built on it runs in `dart test` and under `dart run gerak:check`.
- **`gerak_flutter`** puts poses on widgets and canvases, and adds widgets for text, timelines, scroll, layout and
  depth, plus `package:gerak_flutter/testing.dart` for scene checks and reels. It exports `gerak`, with gerak's
  `Element` hidden behind its other name `GerakElement` so Flutter's own `Element` keeps its name.
- **`gerak_scene`** writes poses to [flutter_scene](https://pub.dev/packages/flutter_scene) nodes for real 3D.

```dart
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

final clock = FrameClock(); // ticks once per Flutter frame
final writer = WidgetWriter(); // puts each pose on its GerakNode
final engine = createEngine<GerakNode>(clock: clock, writer: writer); // one per screen or scene
```

Libraries:

| Import | Holds |
| --- | --- |
| `package:gerak/gerak.dart` | `createEngine`, `createTimeline`, the types, `ManualClock`, `CollectingWriter`, `identity` |
| `package:gerak/moves.dart` | every move and its params, eases, springs, `path`, `stagger`, `seeded`, the 3D math |
| `package:gerak/rig.dart` | `rig` and its spec types |
| `package:gerak/theater.dart` | `Choreography`, `Role`, the ways (`Swing`, `Glide`, `Jump`, `Apart`) and exits (`Back`, `Off`), `checkStates` |
| `package:gerak/tools.dart` | `checkMotion`, `record`, `replay`, `jumpsIn`, the docs reader |
| `package:gerak_flutter/gerak_flutter.dart` | everything above but tools and rig, plus the Flutter clock, writers and widgets |
| `package:gerak_flutter/theater.dart` | `GerakTheater`, `Prop`, `Shared`, plus `package:gerak/theater.dart` |
| `package:gerak_flutter/testing.dart` | `checkScene`, `SceneScript`, `renderReel`, `RepaintTracker`, `fractionalOpacityLayerCount` |
| `package:gerak_scene/gerak_scene.dart` | `SceneWriter`, `SceneSpriteWriter`, `rigSkeleton`, `lensOf`, `pointOnPlane` |

## Setup and teardown

- `FrameClock()` keeps its own millisecond count and asks for a frame only while something moves, so an idle screen
  draws nothing. Inside `checkScene` and `renderReel` every `FrameClock` reads the test's fake clock instead. In a
  plain widget test, which doesn't move real time, give it the time yourself: `FrameClock(now: () => elapsed)`, adding
  to `elapsed` with each `tester.pump`.
- `WidgetWriter()` writes each pose to its `GerakNode`, which repaints only the `Moved` widgets that show it.
- `createEngine<N>(clock: ..., writer: ...)` makes the engine. Make it once per screen, in a `State`, a controller or
  a `ChangeNotifier` provided above the screen; the examples keep it in a "stage" object next to the state machine.
- In `dispose`, call `engine.dispose()`: the engine stops for good and disposes its writer, so a move still running
  when the screen closes writes nothing more. Then stop the clock if nothing else uses it, and dispose each
  `GerakNode`. The order no longer matters: an engine whose writer was disposed first stops too, instead of writing
  to it, and an element made on a disposed engine throws.

```dart
@override
void dispose() {
  engine.dispose();
  clock.stop();
  box.dispose();
  super.dispose();
}
```

`GerakStage` does this for you. It owns the clock, the writer, the engine and the nodes and pausable times made
through it, and `dispose()` lets go of them all:

```dart
final stage = GerakStage();
final box = stage.engine.element(stage.node('box'), const {'x': 0});

GerakStageScope(stage: stage, child: const JarScreen());
```

Gerak's own widgets below a `GerakStageScope` find the engine there, so `engine:` can be left out.
`GerakStageScope.of(context)` reads the stage.

## Pose

A pose (`Pose`, a `Map<String, double>`) is numbers by name, as an offset from where Flutter's layout puts the widget:

- `x` and `y` in logical px, `depth` in px toward the viewer, `perspective` in px (used only when finite and above 0);
- `rotate` in degrees clockwise, `rotateX` and `rotateY` in degrees;
- `scale`, `scaleX`, `scaleY`, and `opacity`;
- any other name, which the widget writer keeps on the node for the app to read (`node.pose['glow']`).

`Moved` builds one `Matrix4` from the pose (`poseTransform(pose)`): perspective, translate, `rotate`, `rotateX`,
`rotateY` in that order, then the scales, each only when carried, and wraps its child in a transform and, when
`opacity` is below 1, an opacity. It only paints: layout and hit testing see the child where layout put it, moved by
the same transform, so a moved button stays tappable where it is drawn.

- Never wrap a moved child in your own `Transform`, `Opacity` or implicit animation that changes the same thing. A
  layout transform goes on a widget outside the `Moved`.
- `identity(name)` is the neutral value of a property: 1 for `scale`, `scaleX`, `scaleY`, `scaleZ` and `opacity`, 0 for
  any other name.

## Nodes and the widgets that show them

```dart
final box = GerakNode(name: 'box'); // name it: the checks report by name
late final element = engine.element(box, const {'x': 0, 'opacity': 1});

Moved(node: box, child: const FlutterLogo(size: 64));
Moved(node: box, builder: (context, pose, child) => Text('${pose['x']?.round()}'));
```

- `GerakNode({name, onRemoved, rest})` holds the latest pose (`pose`, `transform`, `opacity`) and tells its `Moved`
  widgets to repaint. `onRemoved` runs once the engine lets the node go, which is where a list drops the item from its
  state. Until the engine first writes the node, its `Moved` draws `rest` (empty by default: the child as it is,
  opaque, at its layout spot), so a layer that must stay unseen until its element starts takes `rest: {'opacity': 0}`.
  One whose element was removed is offstage.
- A widget that owns its own node mixes in `GerakOwner` and makes it with `own(engine, rest, name:, leave:)`: the node
  is disposed after the engine lets it go, and the widget's `dispose` removes the element (or runs `leave`, such as a
  `removeWith` exit), so the node is never used after it is disposed. `element.gerakNode` is its node for `Moved`.
- `Moved(node:, child:, alignment:)` paints `child` with the node's pose; `alignment` (default center) is the point
  rotation and scale turn around. With `builder: (context, pose, child)` it rebuilds on every pose, for a widget that
  reads a custom key, and passes `child` through unbuilt; prefer `child:` alone when nothing reads the pose. Without
  a `builder` (or `fadeScope`), a `Moved` builds nothing as its node moves: its transform, opacity and offstage are
  render objects that read the node themselves, so a pose costs a repaint only. Pass `repaintBoundary: true` to isolate
  both the enclosing parent boundary (such as a sheet, shadow, viewport, or route) and the child itself while keeping
  outside-bounds hit-testing intact.
- What a pose holds besides its place, turns, scales (`transformKeys`) and opacity is a number for the app to show, such
  as how full a glass is. Show it with these, so that a thing that only moves paints and builds nothing again:
  - `Painted(node:, size:, paint: (canvas, size, numbers) => ...)` paints with those numbers, and again only when one of
    them has changed. `repaint:` is for anything else it goes by, and it builds nothing. Put it in a
    `Moved(repaintBoundary: true)`, as what moves without one is painted wherever it goes.
  - `Posed(node:, pick: (pose) => (pose['count'] ?? 0).round(), builder: (context, count, child) => ...)` builds only
    when what it picks is another one. Pick a number, a bool or a record of them.
  - `node.numbers` is the same as a `ValueListenable<Pose>`, for a painter of your own, and `node.read('fill')` the number
    written, or the one that changes nothing while there is none.

```dart
Moved(
  node: glass,
  repaintBoundary: true,
  child: Painted(
    node: glass,
    size: const Size(40, 60),
    paint: (canvas, size, numbers) => canvas.drawRect(
      Offset.zero & Size(size.width, size.height * (numbers['fill'] ?? 0)),
      Paint()..color = const Color(0xFF7A4B2A),
    ),
  ),
);
```

- `Moved.mirror(node:, child:)` draws a node that another `Moved` shows, at the same pose, without owning it: a
  reflection, a thumbnail, or a small plate that spins as the big one does, all from one element. `place(node)` still
  reads the other `Moved`, and the scene check follows the node there and skips the copy, where two plain `Moved`s of
  one node would show it jumping between them.
- `CanvasWriter<N>(draw: (canvas, node, pose) {...})` keeps the poses of many light nodes, such as particles, and
  `GerakCanvas(writer:, origin:, size:)` paints them all in one `CustomPaint`, in the order they were made. Use it when
  there are hundreds of things, not for widgets.
- `SpriteWriter<N>(image:, sprite: (node, pose) => rect)` is a canvas writer for nodes that are each a part of one
  image, such as coins or sparks in a game: it draws them all in one call. The pose places, turns, scales and fades
  each about its centre. Give `imageScale: 3` for an image drawn for a 3x screen.
- `composeWriters([a, b])` sends every pose to each writer. `routeWriters<A, B>(a, b)` sends a node of type `A` to `a`
  and one of type `B` to `b`, which is how one engine moves widgets and canvas particles, or widgets and 3D nodes:

```dart
final crumbs = CanvasWriter<Crumb>(draw: drawCrumb);
final engine = createEngine<Object>(clock: clock, writer: routeWriters(WidgetWriter(), crumbs));
```

## Ready-made widgets

- `Eased(engine:, opacity:, offset:, scale:, ms:, reduced:, child:)` fades, slides or scales to a value as
  `AnimatedOpacity`, `AnimatedSlide` and `AnimatedScale` do, but on gerak's engine: when a value changes it eases there
  from wherever it is. Use it inside a `Moved` in place of Flutter's own implicit animations, which change the drawing
  beside the pose and so read as "drawn differs". `from:` gives a pose to ease in from on the first build.
- `RollingCount(text, engine:, style:, reduced:)` shows a number or price whose changed characters roll like an
  odometer's, from the right, a little apart. A sign in front stays put, a digit the number grows rolls in, and each
  digit keeps the room of the widest digit so the number does not shuffle sideways (`steadyWidth: false` to turn that
  off). `minDigits: 2` keeps room for two digits, the number at the end of it, so going from 9 to 10 moves nothing
  beside it; with `pad: true` the room is filled with leading zeros instead (`7` shows as `07`). A new `style`, as on
  a theme switch, draws the number afresh rather than rolling it. `name:` names its digit nodes for the scene check.
- `EasedValue<T>(engine:, value:, lerp:, builder:, ms:, ease:, reduced:)` eases any value that can blend, as
  `TweenAnimationBuilder` does, but on gerak's engine: `builder(context, shown, child)` gets the value as it goes, and
  a change midway carries on from what shows. `EasedValue.color(...)` blends colours, for a button whose fill or
  label colour changes with its state, in place of `AnimatedContainer`.
- `GerakSwitcher(engine:, child:, enter:, out:, ms:)` swaps one child for the next as `AnimatedSwitcher` does: the old
  child eases out to `out` (faded and a little smaller by default) and is dropped when it is gone, while the new one
  eases in from `enter`. Give the children different keys, or different types, for a swap. Only the newest child
  takes taps, and `reduced: true` cross-fades without the scale.

```dart
EasedValue.color(
  engine: engine,
  value: playing ? look.accent : look.surface,
  builder: (context, fill, child) => DecoratedBox(
    decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(28)),
    child: child,
  ),
  child: GerakSwitcher(
    engine: engine,
    child: playing ? const Icon(Icons.check, key: ValueKey('done')) : const Icon(Icons.play_arrow),
  ),
);
```

- `SwipeAside(child:, under:, onStart:, onMove:, onLetGo:)` makes a list row swipeable sideways. `onMove` gets each
  step of the finger in px and `onLetGo` the finger's speed, while the row's motion stays the owner's: move it on a
  node of its own, then on let go ask `swipedAside(offset, speed, distance:, fling:, left:, right:)` whether it went
  far or fast enough to go aside, or springs back. `under` lies beneath the row and shows as it moves off (a "Later"
  or "Remove" label). Without `onMove` the row can't be swiped, and its own taps and long presses work either way.
- `RouteFlight(engine:, child: navigator)` above a `Navigator` (as `MaterialApp(builder:)` gives it) flies a widget
  from one page to the next, as an album cover flies from a grid to its page. Mark both places with
  `FlightSpot(tag:, child:)`, then call `RouteFlight.of(context).fly(tag, ms:, arcHeight:)` just before the push or
  pop. It leaves from where the spot on the current page is drawn and lands on the spot of the page that is current
  next, following that page as it slides in; both spots keep their room but hide their child while it flies.

```dart
onTap: () {
  RouteFlight.of(context).fly('cover ${album.id}', arcHeight: 40);
  Navigator.of(context).push(albumRoute(album));
},
```

### Items, shapes and gestures

- `GerakPresence(items:, itemKey:, builder:, layout:)` keeps an item on screen until its exit ends. `enterRest`,
  `enter` and `exit` set the moves, `staggerMs` spreads a batch out, and the other items glide to their new places. A
  leaving item takes no taps and is hidden from screen readers. One that comes back while it leaves turns round where it
  is, in the same widget and on the same node. Pass `selfFade: true` to pair items with
  `AsPicture(node: node, child: ...)` and fade them without an `OpacityLayer` per item. `SliverGerakPresence` does the
  same in a `CustomScrollView` and builds only the items in view.
- `GerakReorder(items:, itemKey:, onReorder:, builder:)` lifts an item on a long press and moves the others aside as it
  is dragged. `onReorder(oldIndex, newIndex)` changes the app's list. It is called at the drop, while the item still
  glides into its slot. When the app saves first, return the `Future`:
  the item waits in its new slot until it completes, and springs back if the list has not changed by then. Screen
  readers get "Move up" and "Move down" actions, and the builder's `ReorderItemContext` has `moveUp`, `moveDown` and
  `moveTo` for buttons. A row that shows its number reads `shownIndex`, which follows the drag; `index` stays the old
  place until the drop.
  The builder runs for every row on each move of the drag, since a row may read the drag's `offset`. When rows are costly
  to build, hand back the same widget while nothing it shows has changed, and Flutter leaves that row alone. Throw the
  kept rows away when anything else they show changes, such as the theme:

  ```dart
  final _rows = <String, (Object, Widget)>{}; // in the State

  builder: (context, song, node, row) {
    final shows = (song, row.shownIndex, row.isLifted);
    final kept = _rows[song.id];
    if (kept != null && kept.$1 == shows) return kept.$2;
    final made = SongRow(song, number: row.shownIndex + 1, lifted: row.isLifted);
    _rows[song.id] = (shows, made);
    return made;
  },
  ```
- `MorphBox(node:, child:)` draws a box whose size and corners come from the pose keys `width`, `height` and `radius`
  (or `radiusTL`, `radiusTR`, `radiusBR`, `radiusBL`), clipping its child instead of stretching it.

## Screens with states

For a screen with several states, import `package:gerak_flutter/theater.dart` (or `package:gerak/theater.dart` in
pure Dart). `GerakTheater<S, E>` takes the current `state` and a list of `Prop<S, E>`s (back to front) and moves each
one to its place for that state. It decides nothing: the app's state is the truth, and `Choreography` compares only
the places, so updating state data without changing a prop's place moves nothing.

```dart
sealed class Order { const Order(); }
final class Packing extends Order { const Packing(); }
final class OnItsWay extends Order { const OnItsWay(); }
final class Delivered extends Order { const Delivered(); }

final parcel = Role<Order, Never>(
  'parcel',
  at: (order) => switch (order) {
    Packing() => const {'x': -60},
    OnItsWay() => const {},
    Delivered() => const {'x': 60},
  },
);
final receipt = Role<Order, Never>(
  'receipt',
  at: (order) => switch (order) {
    Packing() => const {'y': -40},
    OnItsWay() || Delivered() => null, // not there
  },
  away: const {'y': -90, 'opacity': 0},
  leaves: (_, _) => const Off({'y': 60, 'opacity': 0}, Glide(240)),
);
final roles = [parcel, receipt];
```

In Flutter a `Prop` is a `Role` with a `child`, and `GerakTheater` shows them, the first at the back:

```dart
GerakTheater<Order, Never>(
  state: order, // from whatever holds the app's state
  props: [
    Prop.of(parcel, child: const Parcel()), // a role from a file with no widgets in it
    Prop('sign', at: (_) => const {'y': 90}, child: const Sign()),
  ],
)
```

`Prop.always` is for what never moves from its place, and `Prop.during(on:)` for what is there or not; there the
compiler can't find a state you forgot. Inside a prop, `GerakTheater.nodeOf(context)` returns its
`GerakNode` for `Painted` and `Posed`. Each prop sits in a `Moved(repaintBoundary: true)`, so a prop that only moves
paints and builds nothing.

- **Ways (`Go`):** `Go.settle` (default spring), `Go.bounce`, `Go.glide`, `Go.jump`, or `Swing(ms, bounce:)`,
  `Glide(ms, ease:, distance:)`, and `Jump()`.
- **`Apart` and `after`:** `Apart({'opacity': Go.glide}, rest: Go.settle)` gives each number its own way.
  `way.after(ms)` delays a way from the state change (not one timer inside another).
- **Exits (`Back` and `Off`):** returning `null` from `at` (or dropping a prop from `props`) runs `leaves`. `Back`
  returns to `away` and can be called back halfway with the same node and widget `State`. `Off(to, way)` leaves for
  good, so a successor can enter while the old one is still leaving.
- **Time (`timed`):** `(state, now) => ...` drives numbers that change every frame, such as a countdown or progress
  ring, without putting frame ticks into app state.
- **Effects (`effects` and `feels`):** pass a `Stream<E>` to `GerakTheater.effects` (or call `Choreography.tell`).
  Props whose `feels` returns a `Knock` spring and settle back to their place without changing state.
- **Shared numbers (`Shared<S>`):** holds numbers with a place in every state and nothing to show (such as how far a
  drawer is open), backed by a one-role `Choreography`.
- **Testing (`checkStates`):** `checkStates(states: [...], roles: (_) => roles)` tests every state transition and
  mid-flight interruption under full and reduced motion, returning an empty list when every role reaches its place.
- **Reduced motion:** nothing waits and everything is in its place on the next frame, also when it is switched on
  halfway. Only an opacity that glides still fades, and what leaves fades where it is. Put a `GerakMotionScope` round
  the theater, so that it follows the phone's setting.
- **Measuring (`frames`):** give the theater your `FrameLog`, and each change of state is a row of its table.

## Elements and runs

```dart
final card = engine.element(node, const {'x': 0, 'y': 0, 'opacity': 1}); // writes this rest pose at once
final run = card.run(springTo, const SpringToParams(to: {'x': 120})); // starts now
run.change(const SpringToParams(to: {'x': 60})); // starts again from where it is
run.stop(); // freezes where it is
card.removeWith(throwOut, const ThrowOutParams(vx: 200, vy: -500, ms: 600)); // exit, then let go
if (card.stay()) card.springTo({'x': 0, 'y': 0, 'opacity': 1}); // no, come back from where you are
```

- `engine.element(node, rest)` makes the element that writes `node` and writes `rest` at once. Hand each node to the
  engine once.
- Every run starts from where the element is and how fast it moves. Starting a new run on a property mid-motion is how
  to re-aim it: three taps 80 ms apart that each start a `springTo` give one continuous path.
- A run takes over only the properties it returns, for good. A cookie still dropping in `y` keeps dropping while a new
  spring moves its `x`, and once a newer run has taken `x`, older runs never show it again.
- `run.change(params)` starts the same run again from its pose and speed. `run.stop()` freezes it; a run that has not
  reached its `at` is cancelled.
- `run(move, params, lane:, at:, time:)`: `at` is a clock time in ms (`engine.time().current + i * 80`); on a fresh
  element not yet drawn whose lane is empty, a clock run with `at` in the past starts there, so its first frame
  shows it already part-way through; once drawn or once the lane holds runs or releases, a past `at` starts now.
  There are no end callbacks: time things against each other with times the app works out, with
  `engine.after(ms, fn)`, or with `engine.cross` on `engine.time()`. An element made now for a run `at` later
  shows its rest pose until then.
- What `engine.after` starts begins when it was due, although the frame that calls it comes a little later: meanwhile
  `engine.time()` stands at that moment. So timers that start timers keep time.
- `element.set(pose, lane:)` marks a cut and places `pose` immediately in that lane (default `main`), overtaking
  earlier runs on those keys while leaving other keys in the lane alone. A run started right after it sets off from
  that pose, at rest: `card..set({'x': 300})..springTo({'x': 0})`.
- `element.runs()` lists the runs it holds at the clock's now, oldest first, as `RunInfo(lane, move, at, state)` with
  `state` one of `RunStatus.waiting`, `running`, `ended` and `stopped`. Reading it changes nothing.
- When a move returns null, its last pose stays. The built-in moves land exactly on their end pose.
- `element.cut()` marks the next written pose as a deliberate jump: the writer is told, and the checks split the
  element's frames there instead of reporting a jump. Elements derived from it are cut too.
- `remove({at})` takes the element out at the next frame, or at `at`. `removeWith(exit, params, {at})` plays an exit
  move first. After either, calls on the element do nothing (a run on it prints a line in debug builds), and the node's
  `onRemoved` runs when it is let go. `remove(now: true)` on an element already leaving cuts its exit short, so it goes
  at the next frame.
- `stay()` calls either off, as when something comes back while it leaves. What the exit moved rests where it is, and a
  run started right after goes on from there at the speed it had. It returns false once the element is gone: then make
  a new one.
- `element.stop(lane:)` stops every run in that lane, or in all lanes, where they are, as `run.stop()` does for one.
  `stop(waiting: true)` stops only those whose `at` is still to come, and what moves goes on. Call it before asking for
  something else when the element may have been told to move later: a waiting run starts at its time whatever came since.
- A move that throws loses its run. From `run`, `change` or `removeWith` the call is undone and throws; inside a frame
  that run is dropped, every other element still draws, and the frame throws the error once after it finishes.

## Lanes

A run goes in lane `main` unless it names another. Runs in one lane re-aim each other; runs in different lanes
combine.

```dart
card.lane('hover', mode: LaneMode.replace, order: 2);
card.run(springTo, const SpringToParams(to: {'scale': 1.1}), lane: 'hover'); // pointer enters
card.release('hover', ms: 200); // pointer leaves
card.run(oscillate, const OscillateParams(by: {'rotate': 4}, ms: 1200), lane: 'wobble'); // adds
```

- `element.lane(name, mode:, order:, weight:, weightBy:)` declares a lane. `LaneMode.replace` blends over what is below
  (`below + (lane - below) * weight`); `LaneMode.add` combines into it, multiplying the scales, `opacity` and `visible` and
  adding everything else. A run naming an undeclared lane makes an add lane.
- Lanes compose from the lowest `order` up over the rest pose. `main` is replace at order 0; a lane declared without an
  order goes above those before it.
- `weight` is a number from 0 to 1 (default 1); `weightBy` takes a `Signal` instead, such as a smoothed value.
- A run starts from its own lane's pose and speed. A property the lane has not written starts from what is below in a
  replace lane, and from its identity in an add lane.
- `release(name, ms:, at:)` fades the lane out and then empties it, with no jump. A run started in it during the fade
  brings it back.

## Moves

A move is a `Move<P>`: a pure function of the run's own time `t` in ms, `Start start` (the clock time `at`, the `pose`
and `speed` it began from, and the lane's `mode`), the params `P`, and a `World` that can read another element's
pose. It returns a `Pose`, or null once finished and for every later `t`. The keys it returns at `t = 0` are the
properties it moves, and it returns the same keys at every `t`, also when `start.calm` is true. In debug builds the engine
prints a line when a move leaves out a key it returned before.

```dart
final sway = Move<double>((t, start, amp, world) => {'rotate': amp * math.sin(t / 200)}, name: 'sway');
card.run(sway, 4.0, lane: 'sway');
```

Keep a move pure: no `DateTime.now()`, no `Random()`, no frame counting and no state kept between calls. Draw random
numbers in the app with `seeded(seed)` and pass them in as params. That is what lets a run seek, replay, and draw the
same poses at 30 and 60 fps.

| Move | Params | What it does |
| --- | --- | --- |
| `springTo` | `SpringToParams(to:, stiffness:, damping:)` | Springs each property of `to` there, from where it is and as fast as it moves. Defaults 170 and 26. |
| `easeTo` | `EaseToParams(to:, ms:, ease:, wrap:, distance:)` | Eases there over `ms`, from where it is; sets its own speed. Default `Eases.cubicInOut`. |
| `jumpTo` | `Pose` | Is there at once: `set` with an `at`, for a jump that comes later. Marked as a cut, as `set` is. |
| `arc` | `ArcParams(to:, ms:, height:)` | Travels to `to` along a path lifted by `height` toward negative `y` (up on screen), arriving at rest. |
| `kick` | `KickParams(speed:, rest:, stiffness:, damping:)` | Adds `speed` to each property's speed and springs it back: a knock that rings and settles. |
| `shift` | `ShiftParams(x:, y:, stiffness:, damping:)` | Adds `x` and `y` at the start and springs each back to 0. |
| `throwOut` | `ThrowOutParams(vx:, vy:, ms:, gravity:, spin:, fade:)` | Flies off under gravity (default 1200), turning and fading: an exit for `removeWith`. |
| `follow` | `FollowParams(target:, offset:, ms:, props:)` | Joins another element's pose plus `offset` over `ms`, then stays on it. Never ends. |
| `oscillate` | `OscillateParams(by:, ms:, phase:, fromRest:)` | Swings around its start on a sine wave of period `ms`. With a `phase` it starts from rest and is in phase after a quarter period; `fromRest: false` starts at the phase. Never ends. |
| `keyframes` | `KeyframesParams(stops: [Keyframe(at:, to:, ease:)], smooth:)` | Eases through ordered stops. `smooth: SmoothEnd.rest` or `.moving` carries speed through them. |
| `along` | `AlongParams(path:, ms:, ease:, rotate:)` | Travels a `path(...)` at even speed; `rotate: true` turns with the curve. |

`springTo`, `kick`, `shift`, `arc`, `throwOut` and `follow` carry the speed the element already had; `easeTo` sets its
own, unless it runs as `carrySpeed(easeTo)`. A spring rings when damping is below `2 * sqrt(stiffness)`; the defaults sit just under that, settled to the eye
in about half a second.

Wrappers and helpers:

- `loop(move, ms:)` repeats a move every `ms`. A move shorter than `ms` holds where it ended until the next round, so a
  flight and the wait before the next one are one loop. `stepped(move, fps:)` snaps it to a global grid of `fps` frames a second,
  for a deliberately choppy look. `carrySpeed(move, ms:)` has a move that sets its own speed (`easeTo`, `keyframes`,
  `along`) set off at the speed the element has and still land where and when it did. `scrub(move, ms:)` clamps `t` to `[0, ms]` so a value-driven run plays backwards
  when the value falls and never ends.
- `Eases.linear`, `sineIn`/`Out`/`InOut`, `quad*`, `cubic*`, `quart*`, `expo*`, `back*`, `elasticOut`, `bounceIn`,
  `bounceOut`. `backEase(amount:, direction: EaseDirection.outward)`, `springEase(SpringOptions(...))` and
  `cubicBezier(x1, y1, x2, y2)` make more; any `double Function(double)` is an `Ease`.
- `path(svgData)` reads SVG path data (one subpath, every command) and builds its arc-length table once; `pathOf(cubics)`
  does the same from `Cubic` segments.
- `stagger(i, count, each:, from:)` is item `i`'s delay: `from` is `StaggerFrom.start`, `.end`, `.center` or
  `StaggerFrom.index(i)`. Pass it as `at: now + stagger(...)`.
- `seeded(seed)` returns a function of repeatable numbers in `[0, 1)`. `mix`, `clamp` and `wrap` are the small number
  helpers the moves use.
- `spring`, `springMemory` and `springLanding` give a spring's position, how long it remembers a push, and when it
  lands, for moves of your own.

- `SpringOptions.feel(ms:, bounce:)` makes a spring from how long it takes and how much it bounces (0 is none).
  `GerakMotion.standardDefaults` and `expressiveDefaults` hold ready ones: `spatial` for places and sizes, `effects` for
  fades and colours, each `fast`, `normal` or `slow`. Every API that takes `stiffness` and `damping` takes `spring` too.
- `decay` coasts to a stop and `snapTo` coasts to the nearest of its `points`, both from the speed the property has.
  `wrap: {'rotate': 360}` on `springTo` or `easeTo`, or `wrap: 360` on `snapTo`, turns the short way round.
- `distance: {'x': 200}` on `easeTo` says how long the way is that takes `ms`. A shorter way takes less, so a page that is
  turned back halfway is there in half the time. With several properties the one with the longest way to go counts.
- `element.springTo({'x': 60})`, `easeTo`, `kick`, `shift`, `snapTo` and `decay` are short for `run` with the params
  class, and take whole numbers. `pose(x: 60, opacity: 1)` builds a pose whose keys the compiler checks.

In `keyframes`, each stop's ease starts from rest, so speed drops to 0 at an inner stop unless `smooth` is set. Physics
between elements (collisions, stacking) is not covered, since a step that carries state from frame to frame breaks
seek, replay and same-frames; work a collision out ahead of time into `keyframes` or a `path`.

## Values

```dart
final drag = engine.value(0);
final smooth = engine.smooth(drag, stiffness: 90, damping: 18);
card.run(Move<void>((t, _, _, _) => {'rotateY': t * 20}), null, lane: 'tilt', time: smooth);

// in onPanUpdate:
drag.set(details.localPosition.dx / width - 0.5);
```

- `engine.value(initial)` is a number the app provides: a drag, a slider, a scroll. `value.set(n, jump:)` changes it,
  `current` reads it, and `speed` is its rate of change per second from the last 100 ms of sets. With `jump: true`,
  every smoothed follower lands on `n` at once and every element using it is cut for that tick.
- `run(move, params, time: value)` drives a move by the number instead of the clock: `t` is the number. Every `ms` and
  `at` of such a run is in the number's units. Wrap a timed move in `scrub` so it plays backwards and never ends.
- `onValue` and `valueAsPose` (exported by `gerak_flutter` too) save writing a `Move` for a pose that is a function of
  the number:
  `run(onValue, (t) => {'rotateY': t * 20}, time: smooth)` gives the pose for each number, and
  `run(valueAsPose, 'rotateY', time: turn)` puts the number itself under one key. Neither ends, so neither needs
  `scrub`.
- `engine.smooth(value, stiffness:, damping:)` is a read-only `Signal` that springs after `value`, the same spring as
  `springTo`. It is worked out from the sets and the time, so it reads the same at any frame rate and in a replay.
  Many elements can share one.
- `engine.watch(signal, fn)` calls `fn(value)` once per tick in which the signal changed, after the poses are written.
  It is the place for side effects that follow motion, such as `setState` on a label or a sound. It returns a
  function that stops it.
- `engine.watchAny([turn, tilt, near], (values) => ...)` does it for several signals together, once per tick however many
  of them changed: a camera, or a picture made from a few values. In Flutter, `SignalListenable(engine, [turn, tilt])` is
  the same as a `Listenable`, for a `CustomPainter`'s `repaint:` or a `ListenableBuilder`; its `values` read them now.
- `engine.cross(signal, at, (direction) {...})` calls back with `Direction.forward` when the signal goes from below
  `at` to `at` or above, and `Direction.back` the other way. Use it on `engine.time()` for "when this lands", or on a
  scroll value for a section boundary. It returns a function that stops it.
- `engine.derive(node, inputs, fn)` makes an element whose pose each tick is `fn(poses)` of its inputs' poses in that
  same tick. It is how a shadow follows a card, or a rig joint follows its parent. Remove it before its inputs.
- `engine.time()` is the clock's time in ms as a `Signal`, the same object every call, for `watch` and `cross`. It
  cannot drive a run or weight a lane.
- `engine.pausableTime()` is a `PausableTime`: a time of its own, from 0, that the app can `pause()` and `resume()`. A run on it
  (`run(move, params, time: ambient)`) takes its `t` from the ms that time has run since the run started, so a loop
  holds where it is while paused, lets the engine sleep, and goes on from there when resumed, with no jump. Use it for
  ambient motion nobody sees for a while, such as a scene under a sheet. It cannot weight a lane.
- `ambient.setRate(0.25, ms: 200)` turns that time to a quarter of the clock's, evenly over 200 ms: slow motion for the
  runs on it, while the rest goes on. The motion stays smooth through the turn, and a run started while the time is slow
  or paused carries the speed it finds.
- A run started while Flutter builds a frame (in `build`, `didUpdateWidget`, a listener the build calls) is drawn in
  that same frame, so its first pose shows with the new layout. A run started between frames, as from a tap, is drawn
  at the next frame. `engine.draw()` composes and writes every element now; it is rarely needed by hand.

- `value.flingTo(speed:, points:, snap:)` lets a value go on by itself after a drag: it coasts to a stop, or lands on one
  of `points`. A smoothed value trails it all the way, as it trails a finger. `engine.value(0, min:, max:, give:)`
  bounds a value; with `give` it stretches past the edge like a rubber band, so add up the raw drag yourself.
  `rubberBand(pull, min:, max:, give:)` is that stretch, and `unband(shown, ...)` the way back: the pull to start from
  when a finger catches something while it is stretched.
- `run.lands` is when a run ends and `run.settles` when it looks still. `engine.cue('land', run: run)` fires a named cue
  at the landing, and follows it when `run.change` moves it. `engine.onCue` listens, and `GerakHapticCueSink` turns
  cues into haptics.

## Reduced motion

`engine.policy = MotionPolicy.reduced` (or `policy:` on `createEngine` and `GerakStage`) asks every move for less.
`GerakMotionScope(engine:, child:)` keeps it in step with the phone's setting.

- `springTo`, `arc` and `snapTo` go straight to their goal, `loop` holds its first frame, and route flights appear at
  their destination. `easeTo` still plays, since a fade is welcome.
- A move of your own reads `start.calm`, and returns the same keys calm as not. The phone's setting can change while the
  app is open, and a key left out then isn't put back to neutral: it goes to what lies under the run, such as the
  element's rest pose, or stays where it was. A page fade that gives `{'opacity': 1, 'veil': v}` and only `{'opacity': o}`
  when calm can leave the page under its whole veil, so give `'veil': 0` too. An app that starts calm doesn't show the
  mistake: switch on the way, with a `{"calm": true}` step in a scene check.
- With "Remove animations" on, Flutter shortens its animation controllers to 5% of their length, and with them each
  page's transition: 300 ms becomes 15 ms, so pages appear at once. Motion on the engine's own clock keeps its length. For
  a page that really fades then, override `createAnimationController` in your `GerakPageRoute` and give the controller
  `animationBehavior: AnimationBehavior.preserve`.
- A `record`ing keeps the policy it began with, so `replay` draws the same frames.

## Rigs

`package:gerak/rig.dart` builds 2D joint chains as derived elements, so every joint seeks, replays and is checked.

```dart
final joints = rig<GerakNode>(engine, body, RigSpec(
  joints: const [
    Joint(name: 'thigh', length: 40, rest: 90),
    Joint(name: 'shin', parent: 'thigh', length: 40, rest: 90),
  ],
  ik: TwoBoneIk(upper: 'thigh', lower: 'shin', target: const IkPoint(30, 70), bend: Bend.ccw),
), (joint) => GerakNode(name: joint));
```

- Give `rig` its node type, as above: a `const RigSpec` with none is a `RigSpec<dynamic>`, which fails when the joints
  are made.
- `driver` carries `x`, `y` (where the chain starts), `rotate` (its base angle) and one key per joint name, added to
  that joint's `rest`. Angles are degrees from +x toward +y, clockwise on screen.
- Each joint's pose is `{x, y, rotate}` at its end point and absolute angle; put a `Moved` bone on each node.
- `TwoBoneIk` solves two chained joints toward `IkPoint(x, y)` or `IkFollow(element)` every frame, ignoring their
  driver keys; `bend` picks the elbow side. An unreachable target leaves both joints straight toward it.
- For a glTF model's skeleton, use `rigSkeleton` from gerak_scene (see 3D).

## Text

```dart
final split = splitText('Cookie jar', by: SplitTextBy.letters, name: 'letter');
for (final (i, piece) in split.pieces.indexed) {
  final letter = engine.element(piece.node, const {'y': -40, 'opacity': 0});
  letter.run(springTo, const SpringToParams(to: {'y': 0, 'opacity': 1}),
      at: engine.time().current + stagger(i, split.pieces.length, each: 40));
}

SplitText(split, style: const TextStyle(fontSize: 34));
```

- `splitText(text, by:, name:, onRemoved:)` cuts text into letters (by grapheme, so emoji and accents stay whole) or
  words, each with its own `GerakNode`. `split.nodes` lists them. `onRemoved: (node) => node.dispose()` lets each
  node go once its element is taken out, instead of `split.dispose()`.
- `SplitText(split, style:, textAlign:, maxLines:, pieceAlignment:)` lays the whole text out once with a
  `TextPainter`, so kerning and line breaks match plain text, and places each piece as a `Moved` at its measured box
  on the baseline. Screen readers get the whole text as one label and skip the pieces.

### Letter motion

- `LetterMoves` (in `package:gerak/moves.dart`) is how letters come and go: `from` (a new letter's pose before it
  comes in), `letterIn` and `letterOut` (moves told a `LetterCue`: the letter's `place` in its wave, `calm`, and a
  `delay` before the wave starts), and `outMs` (how long a wave of old letters takes to clear). Presets:
  `riseLetters` (rise in one after another, tipping up; lift and fade out), `dropLetters` (drop in on a bounce; tip
  over and fall away), `fadeLetters` and `typewriterLetters`. Calm, each only fades.
- `SwapText(text, engine:, style:, reduced:, moves:)` is a title that changes letter by letter: the old letters go
  with `letterOut`, and the new ones come with `letterIn` once the old are most of the way out. Each text is laid
  out whole by `SplitText`; a leaving one keeps its style, so it never reflows; `fit` scales a long one down to one
  line, and `enter: false` shows the first text at once. Letter nodes are named `<name> i`.
- `TypedText(text:, onChanged:, engine:, style:, caret:)` is text as it is typed, each letter moved on its own (by
  default `dropLetters`). An unseen `EditableText` takes the typing, so the keyboard, cursor keys, selection and
  pasting work as usual, under a `MaterialApp` or a plain `WidgetsApp`. Its caret stands at the field's cursor and
  takes no room; an edit in the middle moves only the letters it changes, and a deleted letter falls from where the
  whole text's layout put it, kerning included. A scene check's `type` step types into it by `fieldKey`, and its
  letters are named `<letterName> i`.

## Timeline

```dart
final timeline = createTimeline<GerakNode>(
  clock: FrameClock(),
  writer: writer,
  ms: 4800,
  loop: true,
  build: (engine) {
    final title = engine.element(titleNode, const {'scale': 0});
    title.run(springTo, const SpringToParams(to: {'scale': 1}), at: 300);
  },
);
timeline.play();

Scrubber(timeline: timeline);
```

- `createTimeline(clock:, writer:, ms:, loop:, build:, label:)` plays a scene that `build` makes on a fresh engine of its
  own, at scene time 0. Everything in `build` is timed with `at` in scene ms.
- `play()`, `pause()` and `seek(time)` move it; `time`, `ms` and `playing` read it; `onTime(fn)` calls back as it moves
  and returns a function that stops it. A seek back rebuilds the scene and plays it to that time on virtual time, so any
  frame is reachable and the same each time. `dispose()` stops it.
- `poses()` returns every node's pose at the current scene time, keyed `label#1`, `label#2` and on (`label` names a
  node, by default its `toString()`), and `cuts()` the nodes cut there, for
  tests.
- `Scrubber(timeline:, step:)` is a hand-drawn bar with play and pause, a track to drag and the time in ms; place it
  yourself, such as at the bottom of a `Stack`. `step` is how far a screen reader's increase moves it (default 1% of
  the timeline). It stops listening when it is removed.

## Scroll

```dart
final controller = ScrollController();
late final progress = scrollValue(engine, controller); // 0 at the top, 1 at the end
late final section = scrollValue(engine, controller, section: sectionKey, span: ScrollSpan.pass);

hero.run(scrub(easeTo, ms: 1), const EaseToParams(to: {'y': -120}, ms: 1), time: progress.value);

ScrollValueRefresh(scroll: [progress, section], child: ListView(controller: controller, children: [...]));
```

- `scrollValue(engine, controller, section:, span:)` turns a `ScrollController` into a 0 to 1 `ScrollValue`. Without a
  section it follows the whole list; with a `GlobalKey` it follows that widget, either as it passes through the
  viewport (`ScrollSpan.pass`) or while it is pinned at the top (`ScrollSpan.pin`). It works out the axis by itself.
- `ScrollValue` has `value` (an engine `Value` to drive runs, weight lanes or smooth), `cross(at, fn)`, `refresh()`,
  `reset(to)` and `stop()`. `reset` jumps the value to `to` (0 by default) past any smoothing, for a scroll view
  that goes away and comes back at another place, such as a sheet's list that opens at the top again. Wrap the scroll view in `ScrollValueRefresh(scroll: [...], child:)` so its values are measured again
  when the view's size or content changes.
- Drive scroll-linked runs by `time: value` and wrap timed moves in `scrub`, so scrolling back plays them backwards.
  Smooth the value with `engine.smooth` for a softer follow.
- `reducedMotion(context)` is true when the platform asks for less motion; jump to the end pose instead of moving.
  `scrollShare(position)` is the 0 to 1 share of a `ScrollPosition`, for custom wiring.

- `scroll.overscroll` is how far the view is pulled past an edge, in px (below 0 at the start). `scrollSpeed(scroll)` is
  the smoothed speed in px a second. `scroll.value.speed` is in shares a second, so it depends on the list's length.
- `nestedScrollValue(engine, outer:, inner:)` is one number across a `NestedScrollView`'s header and body. Without
  `inner`, wrap the view in `ScrollValueRefresh`.
- `CollapsingHeader(controller:, expandedHeight:, collapsedHeight:, builder:, slivers:)` is a header that shrinks as
  its `slivers` scroll. It makes the scroll view itself, so the content moves as far as the finger. `builder` gets the
  progress from 0 to 1 and the overscroll, and `snap` finishes a half collapse on release.

## Routes and swipe-back

A page that opens is motion like any other: its route's animation goes from 0 to 1 as it opens and back as it closes.
Put that number on the engine and the page's motion follows it, whether the route plays, a finger drags it back, or it
turns round half way.

```dart
final open = engine.value(0);
sheet.run(onValue, (t) => {'y': 600 * (1 - Eases.cubicOut(t))}, time: open);
backdrop.run(onValue, (t) => {'opacity': t}, time: open);

Navigator.of(context).push(GerakPageRoute<void>(
  transitionDuration: const Duration(milliseconds: 450),
  onRoute: open.set,
  builder: (context) => Moved(node: sheetNode, child: const SheetPage()),
));
```

- `GerakPageRoute(builder:, transitionDuration:, reverseTransitionDuration:, opaque:, onRoute:, onSecondary:, onShown:,
  onGone:, onRemoved:, onDispose:)` is a page route with no transition of its own: it draws the page as it is, and gerak moves
  it. `onRoute(t)` gets the animation's number every frame it changes, except the frame Flutter's `Hero` lays the
  page out offstage. `onSecondary(t)` gets 0 to 1 as another page covers it. `onShown` runs each time the page has
  finished opening (after the push, and after a drag back that springs open again), where a trip drops its stand-ins.
  `onGone` runs once the page has closed,
  `onRemoved` if the navigator took it away without closing it (`popUntil`, a list of pages), and `onDispose` once
  its widgets are gone. Subclass it to keep a page's motion with its route: override `onRoute`, `onShown`, `onGone`,
  `onDispose` and `buildPage`. The animation runs at an even pace, so ease inside the moves. A slow frame holds the
  transition up instead of making it jump, opening and closing: the first frame is waited for (up to 250 ms), and after
  it no step is longer than 33 ms until 150 ms have been given up in all. A page let go after a drag closes at once.
  `waitsForPage: false` turns this off. In a widget test, pump a transition in short frames, not in one long one.
- `routeValue(engine, ModalRoute.of(context)!)` puts any route's animation on the engine, `MaterialPageRoute` and
  bottom sheets included: a `RouteValue` with `value` (0 shut, 1 open), `secondary` (0 uncovered, 1 covered),
  `cross(at, fn)`, `crossSecondary(at, fn)` and `stop()`. Make it in `didChangeDependencies` and stop it in
  `dispose`.
- `routeValue(engine, route, value: share)` drives a value of the app's own instead: build the motion once against
  `share = engine.value(0)` (in a stage, or a motion file the check can drive with a plain number), and let each
  opening of a sheet bind its route to it. Binding sets `share` to the route's number at once; `stop()` lets it go,
  at its last number.
- `SheetCascade(engine, node, 'row')` (in `package:gerak/moves.dart`) is a sheet's rows on such a value: each row has
  an outer node, `row i`, that follows the sheet (`follow(share, order)`; as a finger pulls it down the rows gather
  away over the first `holdSpan`, the bottom one first) and an inner one, `row i in`, for its way in
  (`arrive(share, now:, order:)` on each opening: the rows wait unseen and come in one after another, top first, once
  the sheet passes `arriveAt`). Draw a row as a `Moved` of `rows.wayIn(i).gerakNode` inside a `Moved` of
  `rows.hold(i).gerakNode`. Under reduced motion the rows only fade; pass `calm` to choose it yourself. `layout: true`
  gives each outer element a `layout` lane for `relayout`. Call `follow` again when rows change order.

```dart
// Built once, in the stage:
final share = engine.value(0);
final rows = SheetCascade(engine, (name) => GerakNode(name: name), 'queue row')..follow(share, order);

// In the sheet's State:
void didChangeDependencies() {
  super.didChangeDependencies();
  _route ??= routeValue(engine, ModalRoute.of(context)!, value: share);
  _stopWaiting ??= rows.arrive(share, now: share.current, order: order);
}
void dispose() {
  _stopWaiting?.call();
  _route?.stop();
  super.dispose();
}
```
- `HandSwipe`, mixed into the route (`class SheetRoute extends GerakPageRoute<void> with HandSwipe<void>`), lets a
  finger drag the route's own animation: `swipeStart()`, `swipeBy(share)` of the screen's width, `swipeTo(progress)`,
  `swipeEnd(speed)` and `swipeSettle(close:)`. Let go past half way, or with a flick, and the page closes from
  there; let go short and it springs open again. Since `onRoute` follows the animation, the motion follows the
  finger.
- `EdgeSwipe(route:)`, in the page's `Stack`, is a strip down the left edge that drags the page back. It leaves
  itself out where the phone keeps the edge for its own back gesture.
- `BackGesture(route:, child:, takes:)` around the page lets Android's predictive back gesture drag it (Android 14
  and later, with `android:enableOnBackInvokedCallback="true"` in the manifest), and close it when the phone commits.
  `takes` says whether the page takes a gesture now. The back button has no finger to follow: handle it in
  `didPopRoute`.

The shop example builds every page on these: `examples/shop/lib/src/ui/product_route.dart`, `sack_route.dart` and
`checkout_route.dart`.

### Ready-made transitions

`GerakPageRoute(motion: RouteMotion.cupertino(), builder: ...)` draws a standard transition instead of a bare page.
The others are `RouteMotion.sharedAxis(...)`, `fadeThrough()`, `predictiveBack()` and `custom(...)`. With `HandSwipe` on
the route, the cupertino page stays under the finger. Under reduced motion they don't travel or change size, and with the
phone's "Remove animations" on they are so short that the page appears at once (see [Reduced motion](#reduced-motion)).

- `veil:` on `sharedAxis`, `sharedAxisScaled` and `fadeThrough` takes the flat colour the pages lie on. The pages then
  fade by that colour drawn over them, one page after the other, which costs a plain rectangle. Without it the page
  itself fades, which costs a layer. Give every page of the app the same one.
- A page that changes size does so as a picture of itself: `sharedAxisScaled`, `predictiveBack`, and `fadeThrough` with
  `scaleFrom:`. What moves inside the page waits until the transition is over. `live: true` keeps the page live, and
  has its text drawn again at every size. Pass `picture: true` to `RouteMotion.custom` if yours changes the size.
- `fadeThrough` keeps the page at its size. Material also grows it a little: `scaleFrom: 0.92`.
- A page that only shows later in the transition is drawn once as it sets off, too faint to see, so its slow first
  drawing doesn't fall in the middle.

For a page that gerak moves, `PageVeil(node:, color:, child:)` is the same veil: it moves the page by the node and draws
the colour over it as strongly as the pose's `veil` says. Give a page wholly under its veil `opacity: 0`, so that only
one page is drawn at a time. `firstLook(t, opacity)` gives that 0 as an opacity too faint to see while the motion sets
off, so the page's slow first drawing comes then and not half-way:
`{'opacity': firstLook(t, t < 0.5 ? 0 : 1), 'veil': ...}`. For a dimming backdrop over a covered route or sheet, use
`Scrim(node:, color:, onTap:)` (or `absorbPointers: true`): it paints inside its own `RepaintBoundary` with 8-bit alpha
quantisation, zero widget rebuilds, and zero `OpacityLayer`.

`RouteFlightState.fly` also takes `morph: true`, which changes the widget's size and corners without stretching it, and
`retarget` sends a flight that is under way to another place with no jump.

## Layout moves

Flutter's layout decides where a widget is; `relayout` lets it glide there from where it was.

```dart
relayout([for (final tile in tiles) tile.element], () => setState(() => items.shuffle()),
    stiffness: 240, damping: 26);
```

- `relayout(elements, change, lane:, stiffness:, damping:)` measures each element's widget, runs `change`, and after the
  next layout measures them again. Each one that moved gets a `shift` on its own lane (`relayoutLane`, an add lane) from
  the old spot back to 0, so it glides from where it was to where layout put it, on top of any other motion.
- `place(node, origin:, drawn:)` is the centre of the node's widget in global px, or relative to another node's widget, or
  null before it is laid out. Use it to aim a `follow` or an `arc` at another widget. It is the layout spot, without
  the node's own pose; `drawn: true` counts the pose too, as a card scaled about its left edge, for a flyer aimed at
  where the target is drawn now.

## Depth and 2.5D

- `Perspective(distance:, alignment:, child:)` gives its subtree one vanishing point, so `rotateX`, `rotateY` and
  `depth` read as 3D. A pose can also carry its own `perspective`.
- `DepthStack(children: [Moved(...), ...])` paints its children by their pose's `depth`, back to front, every frame. A plain `Stack` paints in list order, so a card behind another can draw over it. When order should follow the
  items' own order instead (a newer card always on top), use a plain `Stack` in that order.
- Curved cards, as on a helix or a cover flow: `Snapshot(image:, child:)` keeps a live
  widget laid out but hidden and takes its picture into a `SnapshotImage` after each frame it repaints; `BentMesh(size,
  radius:)` bends a card round an upright cylinder as a grid of triangles, `cardMatrix(layer:, card:, node:,
  distance:)` is the matrix a `Perspective`, a centred `Stack` and a `Moved` would give a flat card, and
  `mesh.project(matrix)` puts the grid on screen to draw the picture with `Canvas.drawVertices`. `mesh.locate` traces
  a tap back to the spot on the flat card, to hit-test `SnapshotImage.box`.

## 3D with flutter_scene

`gerak_scene` moves [flutter_scene](https://pub.dev/packages/flutter_scene) nodes. flutter_scene is pre-1.0 and pinned
at 0.25.1; it needs Flutter 3.47.6 or newer, and apps run with `--enable-flutter-gpu`
(`flutter run -d windows --enable-flutter-gpu`). Its world is right-handed, as gerak's 3D math and glTF are: +x
right, +y up, +z toward a camera that looks along -z, and a positive `rotateY` turns a node's front from +z toward
+x. A scene written for 0.24 draws as its mirror until its hand-written z values, `rotateX` and `rotateY` change sign
(and a model's parts, which 0.24 drew under a mirror, keep theirs). Tests that touch flutter_scene call
`FlutterScene.ensureInitialized()` first, as in a `test/flutter_test_config.dart`.

```dart
final sceneWriter = SceneWriter();
final engine = createEngine<Object>(
  clock: clock,
  writer: routeWriters<Node, GerakNode>(sceneWriter, WidgetWriter()),
);
final block = engine.element(blockNode, const {'y': 0});
block.run(springTo, const SpringToParams(to: {'y': 2, 'rotateY': 90}));
```

- `SceneWriter(custom:)` sets each node's local transform from the pose: `x`, `y` and `depth` (as z) in world units,
  `y` up as flutter_scene has it, the turns in gerak's order (`eulerOrder3d`, `Rz * Rx * Ry`), and the scales. It reads
  each node's rest transform once and writes the pose on top of it. `custom` takes keys of your own, such as a
  material's colour. `poseOf`, `opacityOf` and `labelOf` read back what it wrote, for tests.
- `SceneSpriteWriter(columns:, rows:, cell:, size:, from:)` draws many small pictures that face the camera (snow, smoke,
  sparks) in one call, each hidden by what stands in front of it. Add its `node` to the scene, and set its `texture`, a
  grid of cells, once flutter_scene is ready. Give `Scene.warmUp` its `warmUpNode()` in `extraNodes`, or the first sprite stutters. `cell` picks a node's picture, `size` its size in
  scene units, and `from` where its `x`, `y` and `z` count from, asked once as it first shows.
- `rigSkeleton(engine, driver, spec, jointOf, turnKey:, rest:)` lays a `RigSpec` chain onto a glTF model's joint
  nodes (`jointNamed(root, name)` finds one), so `rig` and `TwoBoneIk` bend a real skinned model; `rest` gives a bone's
  rest angle in the model when it doesn't point along its parent's x axis. The arm example keeps a fingertip on a ball
  you move.
- The 3D math in `package:gerak/moves.dart` works in world units: `project3d(point, lens, stage)` says where a world
  point lands on screen, `unproject3d` goes back from a screen point at some depth, and `viewSize3d` gives the world
  size the view spans at a depth. `Lens3d(x:, y:, z:, rotate:, rotateX:, rotateY:, fov:)` is the camera, `Stage3d` the
  view's size in px.
- `lensOf(camera)` turns a flutter_scene `PerspectiveCamera` into a `Lens3d`, and `pointOnPlane(camera, screen,
  viewSize, origin:, normal:)` finds where a tap lands on a plane in the scene.
- `package:gerak/tools.dart` turns poses into quaternions in the same Z-X-Y order: `quaternionFromEuler3d(pose)`,
  and `quaternionFromEuler3dAngles(rotate:, rotateX:, rotateY:)` without a pose map, for a writer that runs every
  frame. `turnBetween(a, b)` is the angle in degrees between two poses' turns, the short way round.
- `visible` hides a node while it is 0 or less and leaves its materials alone, where `opacity` 0 hides it only after
  fading them, which turns them to blending. Use it for a model out of sight, such as a toy sunk into a shelf: carry it
  from 1 to 0 in the same move that sinks it, and the node stops drawing once it is there.
- Widget tests that draw the scene need `flutter test --enable-impeller --enable-flutter-gpu`; pure pose tests read
  `sceneWriter.poseOf(node)` and need no GPU.

## Keeping it smooth

Most frames cost little in gerak itself; what costs is what the writers ask Flutter and the GPU to do. On a phone, these
are what made the difference in the shop example. To hunt down a stutter, follow the order in the `gerak-smooth` skill
(`skills/gerak-smooth/SKILL.md`). To plan a whole app, start with the `gerak-app` skill.

- **A fade costs a layer.** `Moved` fades its child through an `Opacity`, and anything between 0 and 1 draws the child
  into an offscreen layer first (`saveLayer`), which on a phone's tiled GPU breaks the frame into extra passes. Ways
  round it:
  - `Scrim(node: ..., color: ..., onTap: ...)` for a dimming backdrop or veil: it paints a flat rectangle inside its own
    `RepaintBoundary` with 8-bit alpha quantisation, zero widget rebuilds, zero `OpacityLayer`, and automatic tap-gating
    through `Moved.hiddenBelow`. Pass `absorbPointers: true` when a visible scrim should block touches without a tap
    callback.
  - `Moved(fadeScope: true, child: ...)` for a whole piece of chrome, a header or a button: it passes the opacity down
    in a `FadeScope`, and the widgets inside read `FadeScope.of(context)` and fade their colours with `fadeColour` and
    `fadeTextStyle`. Where the parts overlap, they show through each other while they fade, which a layer would hide.
    Words that fade this way are laid out again in every frame, so keep it for a few short labels.
  - `Moved(node: n, selfFade: true, child: AsPicture(node: n, child: ...))` (or `selfFade: true` on `GerakPresence` /
    `SliverGerakPresence` with `AsPicture`) for a group of words, a card, or a complex painted icon: it fades one
    picture of the child, taken as the fade starts. `FadesApart` sets a part of it apart, for what is under it to show
    through. When a child only overflows sideways, pass `bleedInsets` instead of uniform `bleed` so you do not inflate
    vertical bitmap area.

  `CanvasWriter(selfFade: true)` does the same for a canvas: `draw` fades its paints by `pose['opacity']` instead of a
  layer per node. For a whole page on a flat colour, draw that colour over it instead: `PageVeil`, or `veil:` on a
  `RouteMotion`.
- **Text that changes size is drawn again at every size.** Flutter's graphics engine draws each letter again for every
  size it is seen at, in small steps, and keeps them all in one store, which holds a frame up when it has to grow. Keep
  a page, or any large piece of text, at its size while it moves, or scale a picture of it:
  - `AsPicture(node: n, oversample: maxScale, child: ...)` when a `GerakNode` scales (`scaleX`/`scaleY` ≠ 1): it draws a
    cached picture while scaling or fading and returns live automatically at scale 1. Always place `AsPicture` *inside*
    `FlightSpot` (never outside, where `FlightSpot`'s `Visibility.maintain` hides it via `Opacity(0)` and wastes
    snapshots).
  - `FittedBox(child: AsPicture(oversample: maxScale, child: ...))` when a box scales it without a node, or a
    `RouteMotion` with `picture`. Give `oversample` the largest scale it is shown at, or it blurs there.
- **Draw a rim and a shadow once.** A sticker's rim is often drawn as twelve copies of the picture in a circle and its
  shadow as some more, all again in every frame. `Rimmed(image: cutOut, rim: 4, color: white, shadow: Shadow(...))` draws
  them once and keeps them as one picture. Measured on a phone with four large stickers that move: 32% late frames with the
  copies and none with `Rimmed`. It isn't for a picture that changes in every frame, such as a live 3D figure.
- **Isolate moving parts, ink ripples, and `Hero` shuttles.**
  - Pass `repaintBoundary: true` on `Moved` when a moving header, step bar, or panel sits inside a sheet shadow,
    `Viewport`, or stacked route: it places repaint boundaries on both sides of the transform so movement dirties
    neither the enclosing parent nor the child, while preserving outside-bounds hit-testing.
  - Wrap Material `FilledButton`/`InkWell` triggers that open a route in a `RepaintBoundary` so their 300–500 ms ink
    ripple does not repaint the covered sheet behind the new route.
  - Wrap custom-painted children inside a `Hero` `flightShuttleBuilder`'s `FittedBox` in a `RepaintBoundary` so they do
    not repaint at every interpolated rect size.
  - Use granular `MediaQuery.sizeOf`, `paddingOf`, `devicePixelRatioOf`, and `viewInsetsOf` (never `MediaQuery.of`) on
    stacked routes so keyboard frames don't rebuild covered pages underneath.
- **A picture is the wrong choice** for a child that changes while it moves, such as a rolling price, since each change
  takes a new one; for a 3D view or a video; and for a very large box, since a picture takes four bytes for each pixel
  and `oversample: 2` takes four times as many.
- **A steady 60 can look better than an uneven 120.** On a 120 Hz screen a frame has 8.3 ms, and motion that makes only
  some of them is uneven. `SteadyBinding.ensureInitialized()`, first in `main`, draws on every second refresh on
  Android, and begins the next frame at once after one that took a little too long. Scrolling then never runs at 120
  either, so measure first. It also keeps the app off the slow cores after a touch, where some phones hold it for a second.
- **Many alike things are one element.** Each element costs its lanes and runs every frame it is awake. Things that all
  follow one rule, such as snow, are best as one element whose move gives the time (`{'t': t}`), with the painter
  placing every flake from it: 48 flake elements became one. Keep an element each for things that react on their own,
  such as sparks thrown from a tap.
- **Stop what nobody sees.** Run ambient motion (a sway, twinkling lights, an idle `oscillate`) on
  `engine.pausableTime()` and pause it while it is covered or off screen. A paused run costs nothing and carries on from
  where it stopped.
- **Don't draw 3D that is out of sight.** Give a model sunk into another or behind a wall `visible: 0` (see
  [3D with flutter_scene](#3d-with-flutter_scene)): every mesh in it stops drawing.
- **A page's first frame builds only what that frame shows.** On a tall page that slides in, build the places flights
  and heroes land on in the first frame, and gate heavy below-the-fold sections behind a `ValueNotifier<bool>` inside
  `ValueListenableBuilder` (never full-screen `setState`), staggered past the F2–F3 snapshot frames. Measure both F1 and
  F2: deferring a small form on a shallow sheet can make F2 worse mid-slide. Instantiate later-step sub-stages lazily,
  and `precacheImage(ResizeImage(...))` thumbnails with matching cache sizes before a summary sheet opens.
- **Measure on the phone.** Run a profile build on the slowest device you target, and judge by the frames the screen
  shows. Compare two builds by running them in turn, A B A B, since a phone that warms up slows down by more than most
  changes save.

- `PauseWhenHidden(time: ambient, child: ...)` pauses a pausable time by itself while its child is scrolled away, covered
  by a page, in a hidden tab or in the background. `GerakTickerScope` does so for `TickerMode` alone.
- `GerakPerfOverlay` shows frame times and `engine.stats()`: the elements awake, the runs and the writes.
- `FrameLog` writes down each page's slow frames, for a stutter that comes now and then: when in the motion they came,
  how long the UI thread and the GPU took, and what the app noted then. It does nothing until `start()`, so start it only
  in a test build. Give its `observer` to `navigatorObservers`, or call `begin(what, progress:)` and `end()` yourself,
  and add what happened with `note(what)`. For an app with states on one page, call `change('idle > ready')` to follow
  the move (`moves:`, default 1400 ms) and then `'idle > ready, after'` (`rest:`, default 2 s) to catch work drawn at
  rest. Pass `onReport: FrameLog.printJson` to print `FRAMES {...}` JSON lines (slow frames split into lines below
  Android's ~1000-character limit) for a tool that reads logcat, and `counters: {'3D pictures skipped': () => scene.pacedFrameCount}`
  to record counter differences over each stretch. `FrameLogBinding.ensureInitialized()`, first in `main`, also times
  build, layout and paint apart and notes messages to the phone. Read it with `adb logcat -s flutter`, lines starting
  `FRAMES`. Each report has a line for the middle of the motion, from 10% to 90% of the way, with its longest gap
  between frames and worst GPU time: judge by that one. A gap in which no frame was asked for, as after a landing, is
  not counted as slow.
- `dart run gerak_flutter:phone phone.json` measures an app on a real Android phone. It starts the app, plays the steps
  in the file, and makes one table of the lines that `FrameLog.printJson` wrote. A second one says what the screen really
  showed in each step with a `name`: believe that one first. Several ways to run the app are played in turns (A B A B)
  and compared. The phone must be unlocked, with Do Not Disturb on, and is left alone as soon as
  another app is in front:

  ```json
  {
    "app": "com.example.shop",
    "ways": {"with shadows": {}, "without": {"properties": {"debug.shop.shadows": "off"}}},
    "steps": [{"name": "open", "tap": [0.5, 0.8], "wait": 1500}, {"back": true, "wait": 1200}]
  }
  ```

  Places are shares of the screen from 0 to 1, times are in ms, and a way may have an `"apk"` of its own. `--dry-run`
  shows what it would do, `--slow` lists the slow frames, and `--json` keeps all the numbers.
- `GerakInspector` slows motion down, freezes and scrubs the last few seconds, and shows a tapped node's lanes and runs.
  It is off outside debug builds.

## Same calls, same frames

Every frame is a function of the calls made and their times, never of how fast the device draws. That is what makes
seeking, replays and the checks possible.

- `ManualClock()` is a clock you move, for tests: `step(ms)` and `to(time)` move it and run the frames that were asked
  for, and `set(time)` moves it without a frame, as when a tap lands between two frames. `CollectingWriter(clock)` keeps every
  pose written with its time (`writes`), and every cut (`cuts`) and detach (`detached`).
- `engine.onCall(fn)` reports every call made on the engine, its elements, runs and values. `record(engine)` keeps
  them (`Recording.calls`, `stop()`), and `replay(calls, clock:, writer:, times:)` makes them again on a fresh engine,
  drawing a frame at each of `times`. A replay of a recording draws the same poses.
- `seeded(seed)` for anything scattered; never `Random()` in a move.

## Rewind

An engine made with a `history` can show its last seconds again, and go on from any moment in them:

```dart
final engine = createEngine<Object>(clock: clock, writer: writer, history: 5000);

// Each frame while the button is held, twice as fast as it played:
engine.rewindTo(engine.time().current - 2 * frameMs);

// When it is let go:
engine.resume();
```

- `rewindTo(time)` puts every element where it was at `time`, forwards or backwards, and holds it there. The poses are the
  ones it drew then, not a film played back, so any speed is smooth. It gives the time shown, which is kept within the
  history. `engine.rewinding` tells whether it is held.
- `resume()` goes on from there at the speed everything had, as if nothing after it had happened. A new run, or any call
  that changes the motion, resumes by itself first: a hero caught in the middle of a rewind flies on from there.
- Runs, values, pausable times and the motion policy go back too. A node taken out since comes back, and one made since
  is let go. Timers from `after` and cues that went off since are due again.
- What the app keeps itself, such as a score or which level it is, is the app's to put back.
- `engine.time()` goes back with the rewind, so read it rather than the clock for the `at:` of a run.
- A node taken out hides at once, but `GerakNode.onRemoved` waits until no rewind can bring it back. Widgets that wait
  for it to close a gap (`GerakPresence`, `GerakReorder`) belong on an engine without a history.
- `GerakStage(history: 5000)` makes its engine with one. Without a history nothing is kept and `rewindTo` throws.

## Checking the motion

A motion file is a Dart function that builds elements on a scene's engine and returns its inputs. It imports only
`package:gerak`, so the same function runs in the app with real nodes and in the check with stand-ins.

```dart
// motion.dart
MotionInputs jar<N>(MotionScene<N> scene) {
  final engine = scene.engine;
  var count = 0;
  return {
    'add': () {
      final cookie = engine.element(scene.node('cookie'), const {'y': -200});
      cookie.run(springTo, SpringToParams(to: {'y': 0, 'x': (count++ % 5) * 40.0}));
    },
  };
}
```

```json
{"bursts": [[{"call": "add"}, {"call": "add", "after": 80}], [{"probe": "after add"}]], "settle": 3000}
```

`dart run gerak:check motion.dart script.json --name jar` (add `--text` for a short summary instead of JSON) plays the script three ways on a manual clock: waiting for
rest between bursts, overlapping them, and at 30 and 60 fps. It reports:

- `errors`: an input that throws or a script that doesn't parse;
- `jumps`: an element moved too far in one frame, by key group (`position`, `turn`, `scale`, or a key alone);
- `settledOff`: hurried input ends somewhere else than patient input, so the end pose depends on timing;
- `frameRate`: a pose differs between frame rates, which means time or randomness inside a move;
- `stillMoving`: elements not at rest when the script ends, a sign that `settle` is too short or a move never ends;
- `probes` and `runs`: poses and runs at each `probe` step.

`clean` is true when `errors`, `jumps`, `settledOff` and `frameRate` are all empty.

An app calling `inputs['add']!()` finds a typo or a wrong argument only when it runs. Declare the inputs typed
instead: `Input0`, `Input<A>`, `Input2<A, B>` and `Input3<A, B, C>` each take the name the check calls and a typed
function, and are called as functions. Keep them in a small class with an `inputs` getter, `inputsOf([...])`, which is
the map the check calls by name (a JSON number arrives as a `double`, and `Input<int>` takes a whole one). A second
constructor of `Input.idle(name)`s switches the part off, as a character asleep, and the compiler keeps its names in
step with the real ones:

```dart
final class Jar {
  final Input0 add;
  Jar({required this.add});
  Jar.idle() : add = const Input0.idle('add');
  MotionInputs get inputs => inputsOf([add]);
}

Jar jarWith<N>(MotionScene<N> scene) => Jar(add: Input0('add', () { /* as above */ }));

MotionInputs jar<N>(MotionScene<N> scene) => jarWith(scene).inputs; // for the check
// In the app: final jar = jarWith(scene); jar.add();
```

For a map-style motion, `idleInputs(inputs)` gives the same keys, each doing nothing.

A step is `{"call": "name", "args": [...]}`, `{"sweep": "name", "from": 0, "to": 1, "ms": 800}` (called every
1/60 s, for a drag or a scroll), or `{"probe": "label"}`; `"after": ms` waits before it. `"limits"` sets per-element
jump limits. In a test, `checkMotion(jar, parseMotionScript(json))` returns the same `MotionReport`.

## Checking a scene

`checkScene` drives the real app in a widget test on the fake clock and follows every `GerakNode` on screen, and the
numbers of those that only a painter shows.

```dart
testWidgets('jar scene is clean', (tester) async {
  final report = await checkScene(
    tester,
    () => const JarApp(),
    SceneScript.parse('{"steps": [{"tap": {"key": "add"}}, {"wait": 400}, {"frame": "after add"}]}'),
    sheet: 'build/sheet.png',
  );
  expect(report.errors, isEmpty);
  expect(report.jumps, isEmpty);
  expect(report.findings, isEmpty);
});
```

- Steps: `tap` and `drag` (with `by` and `ms`) on a target found by `key` (a `ValueKey<String>`), `text`, `tooltip`
  or `semantics`; `type` (with `text` and `ms`, 60 ms a letter by default) taps a text field, or the one inside the
  target, and types after what it holds, a letter at a time; `calm` (`true` or `false`) switches reduced motion on or off
  from there on, as the phone's setting would; `hold` (with `ms`, default 700, and an optional `by` and
  `moveMs`) presses still long enough for a long press, then moves while held, then lifts; `wait` in ms; and `frame`
  to put that moment on the contact sheet. `settle` (default 3000) is how long it plays after the last step. A
  `drag` goes down and moves at once, so it never makes a long press; a `drag` of `[0, 0]` still sends a move of zero
  length, which a long-press move or pan handler sees, so use `hold` for a press.

```json
{"steps": [{"type": {"key": "name"}, "text": "Back day", "ms": 600},
           {"hold": {"text": "Squat"}, "ms": 700, "by": [0, 120], "moveMs": 300}]}
```
- The report holds `errors`, the `nodes` followed and how many `moved` (0 means nothing was checked), `jumps` (including a node
  drawn somewhere else for a single frame, the usual sign of a layout change drawn a frame before its offset, and a
  number such as `bar number fill`, judged by the range it covers; `allowNumberJumps` names what may jump, `'bar'` or
  `'bar.digit'`, and a `set`, a `jumpTo` and a `cut` never count), and
  `findings`: drawing that differs from the pose (a second owner of the transform, named with the widget that built it,
  such as `FadeTransition in AnimatedOpacity`; for Flutter's own implicit animations it suggests `Eased`) and a moving
  node left resting over text it can be seen over (`allowOverlap` names the nodes where that is meant, and `'title *'` covers `title` and every node named after it, such as the letters of a `SwapText` named `title`; a node turned
  about its own centre is tested by its upright box, so a round plate that spins keeps the room it has at rest, and a node still fading, as a switcher's children do, is not resting yet), and
  "drawn unmoved", a `Moved` drawn as it is until the engine first wrote its node, whose first pose then faded it or
  put it somewhere else in one frame (a veil whose element only comes when its guide starts).
  A node drawn inside another named node is named with it, as `roll in#19 (in track 3)`. Text that is
  hidden, offstage, scrolled or clipped out of view, or under a solid surface painted between it and the node, such as
  a page pushed over it, is not counted. `stillMoving` lists nodes still moving when `settle` ran out; `idle` names
  nodes that loop for as long as the screen shows, such as a creature breathing, which the wait does not wait for and
  the report does not list. `warnings` names a `Moved` whose node no element writes the whole check and one kept offstage the whole check; they do not make the report unclean.
  Time runs on the test's fake clock, so a scene that comes fully to rest between steps keeps step with the script.
- `size` sets the window (check a phone size too), `padding` its notch and home bar (`MediaQuery.padding`), `fps` the
  frame rate, and `sheet` saves a PNG contact sheet of the `frame` steps to look at once. `renderReel` takes `padding`
  too.

- `calm: true` checks the scene under reduced motion and reports nodes that still travel, turn or grow
  (`allowReducedTravel`), and motion that plays for over 5 s (`allowAutoMotion`). To switch it on while the scene runs,
  use a `{"calm": true}` step: both checks then look only at what comes after it. It doesn't shorten page transitions, as
  the phone's setting does.
- "Dropped keys" is a move that stopped returning a key it returned before, as one that leaves a key out when it is calm
  (`allowDroppedKeys`).
- `checkCost: true` reports large fades that draw offscreen for many frames (lower `costlyOpacityArea` from its
  40 000 px² default to catch smaller `saveLayer`s on buttons and headers), elements still awake at rest, and a
  `Snapshot`, or an `AsPicture` without a node, whose picture was taken again more than twice with nothing changed
  (`maxSamePictures`, `allowSamePictures`): keep the widget it pictures so it does not rebuild. It also reports 20
  letters or more that one move drew at more than 6 sizes (`resizedTextLetters`, `maxTextSizes`, `allowResizedText`),
  and two kinds of work that nobody sees: "same build" is a widget built again in 10 frames in a row or more while what
  it shows stays the same, so give it `Posed` or less to listen to; "hidden paint" is a repaint boundary of over a
  quarter of the page that is painted again in 20 frames or more while something lies over it, or nothing is on it, so
  leave it out with `Offstage`, or stop what moves in it.
- `checkRepaints: true` finds what still shows something old, as a painter that nobody told to paint again does. After every
  step it holds the page against the same page with everything on it built and painted anew, as a hot reload does, and
  reports an "old picture" where the two differ by more than a pixel's shift. Turn it on when you make something paint or
  build less. A `State` that keeps something across builds has to let go of it in `reassemble`, or this can't see
  through it.
- For per-frame repaint and layer regression tests, `package:gerak_flutter/testing.dart` also exports `RepaintTracker`
  (counts direct picture repaints on an enclosing repaint boundary, ignoring nested boundaries) and
  `fractionalOpacityLayerCount` (counts active `0 < alpha < 255` `OpacityLayer`s).
- `structuredFindings` has each finding as a typed `SceneFinding`, and `cues` the cues that fired. A `fling` step lets a
  drag go at speed.

## Rendering a reel

```dart
testWidgets('render the bumper', (tester) async {
  final report = await renderReel(tester, () => const BangMotionApp(),
      ms: 4800, out: 'build/reel', verify: true, sheet: 'build/reel/sheet.png', mp4: 'build/reel.mp4');
  expect(report.errors, isEmpty);
  expect(report.same, isTrue);
});
```

`renderReel` steps a timed app frame by frame on the fake clock and saves a PNG per frame to `out`. `verify: true`
renders twice and compares the two (`verified`, `same`, `differences`). `sheet` saves `sheetFrames` frames on one
image, and `mp4` joins the frames with ffmpeg, which must be on the path. Both checks run inside `flutter test`.

An interactive app can be filmed too: pass the same `SceneScript` that `checkScene` walks as `script`, and
`renderReel` plays its taps, drags, typing and holds at their frames, for as long as the script takes plus its `settle`. A tap or
drag with nothing to press is listed in `errors`.

```dart
final report = await renderReel(tester, () => const ShopApp(), script: trip, fps: 30,
    out: 'build/reel/trip', verify: true, size: const Size(390, 844), mp4: 'build/reel/trip.mp4');
```

With `against:` it tells whether a change of the code changed anything that is seen. Each frame is compared, pixel for
pixel, with the approved picture of the same name in that folder. `report.pictureDifferences` says what differs, as a
`ChangedPicture`, a `ResizedPicture`, a `NewPicture` or a `MissingPicture`, and `report.diffSheet` is a picture of the
first 20 frames that changed: as approved, as now, and where. Look at that sheet; when all of it is wanted, approve it
with `flutter test --update-goldens`, which puts the frames in the folder in place of the old ones. Another operating
system or Flutter version draws text a little differently, so approve and compare on the same machine.

```dart
final report = await renderReel(tester, () => const BangMotionApp(),
    ms: 4800, out: 'build/reel', against: 'test/goldens/bumper');
expect(report.pictureDifferences, isEmpty, reason: '$report');
```

To film an app that runs, in a browser or on a phone, give its stage a `HeldClock`. Its time stands still, whatever
Flutter draws, until `forward` moves it on, so the program that takes the pictures decides how far the motion is:

```dart
final held = HeldClock();
final stage = GerakStage(clock: held);

// The program outside calls this, takes a picture, and calls it again.
registerExtension('ext.reel.forward', (_, args) async {
  await held.forward(double.parse(args['ms']!)); // done once the frame with that time is drawn
  return ServiceExtensionResponse.result('{}');
});
```

## Command line

| Command | Does |
| --- | --- |
| `dart run gerak:check motion.dart script.json --name <function>` | The motion check as JSON on stdout (`--text` for a summary); exit 1 when it finds something, 2 when it can't run. |
| `dart run gerak:docs <name>` | Prints the doc comment and signature of an export of gerak, gerak_flutter or gerak_scene (the ones the app depends on), such as `springTo` or `Engine.watch`; with no name, lists them all. |
| `dart run gerak:skills` | Installs the gerak, gerak-app, gerak-check, gerak-smooth and gerak-states agent skills into `.claude/skills` (`--dir` for another folder); `--check` lists files that are missing or differ. |

An app that depends only on gerak_flutter runs the same commands as `dart run gerak_flutter:<command>`.

## Examples

Each example has its own README and tests, and the bigger ones split into a state machine in a `ChangeNotifier`
(provided with `provider`), a motion "stage", and the widgets.

| Example | Shows |
| --- | --- |
| `gerak_flutter/example` | The cookie jar: springs, a throw-out, canvas crumbs, split title text, a status line that swaps with `SwapText`, a path swoop. |
| `gerak_scene/example` | Blocks in flutter_scene moved by gerak springs. |
| `examples/shop` | A toy shop: page transitions, a gerak-own hero, a 3D turntable, a checkout, and a scene check of the whole trip. |
