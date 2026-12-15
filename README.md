# gerak for Dart and Flutter

A port of [gerak](https://github.com/chahyasantoso/gerak): the app adds, changes and removes
movements on its elements, and gerak keeps the motion continuous, combined, timed and repeatable.

## Packages

- `packages/gerak`: the pure Dart core (engine, lanes, values, smooth, watch, cross, derive, and the
  timeline) and the
  moves (springTo, kick, shift, easeTo, arc, throwOut, keyframes, follow, oscillate, loop, scrub,
  stepped, stagger), plus record and replay in `package:gerak/tools.dart`. No Flutter import.
- `packages/gerak_flutter`: a frame clock, a widget writer (`GerakNode` and `Moved`), a canvas
  writer (`CanvasWriter` and `GerakCanvas`), `composeWriters` / `routeWriters`, `splitText` with
  its `SplitText` widget, the `Scrubber` widget for timelines, and `DepthStack` with `Perspective`
  for 3D scenes. It exports the
  core too, with `Element` as `GerakElement` so Flutter's own `Element` keeps its name.
- `packages/gerak_flutter/example`: the cookie jar demo, with cookies as widgets, crumbs on a canvas
  and a split title.
- `packages/gerak_flutter/examples/helix`: a list builder on a 3D helix that you drag, fling, scroll
  or tap, and a tour of one full turn with a scrubber.
- `packages/gerak_flutter/examples/lists`: gerak with Flutter lists, three ways in one app: items
  that spring in and are thrown out in a `ListView`, a cover flow posed by a `ListView`'s scroll, and
  the helix turned by a real scroll view with snapping.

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
```

## 3D

The widget writer reads `x`, `y`, `depth`, `perspective`, `rotate`, `rotateX`, `rotateY` and the
scales, so a `Moved` can sit and turn in 3D. Put the moved widgets in a `DepthStack` so they paint far
to near by their `depth` each frame (a plain `Stack` paints in list order), and wrap it in one
`Perspective(distance: 800)` so they share a vanishing point.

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

## A Dart note

`element.run(move, params)` infers its params type from both arguments, so write `1000.0` rather
than `1000`, and `<String, double>{'x': 60}` for a pose literal passed as params.

## Not ported yet

The rig, path and 3D math, the three.js writer, the page tools (including the global timeline
registry they read) and scroll values.
